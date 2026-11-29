-- Core Legal & Governance Engine, phase 6: personal devices and accounts, and AI governance.
-- Spec: docs/knowledge-base/legal-governance/09-personal-devices-and-accounts.md, 10-ai-governance.md,
--       15-implementation-plan.md (phase 6).
--
-- Law behind it (VERIFIED, Gov't Code ch. 552): official-business communications are public information on
-- any device (§552.002(a-2)); staff must forward or preserve them (§552.004(b)); staff have no property right
-- in them (§552.233). Whether a particular AI prompt or output is a record is an interpretation
-- (R-TX-AI-001, LEGAL REVIEW REQUIRED), so nothing here classifies AI content automatically.

-- ---------------------------------------------------------------- AI vendors and models
-- The registry records each vendor's terms. Whether a vendor is APPROVED is a district policy decision made
-- through the legal configuration lifecycle (setting ai.approved_vendors, 0069).
create table ai_vendors (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  dpa_reference   text,                          -- data processing agreement on file
  district_hosted boolean not null default false, -- runs on the district's own server (docs/security.md)
  zero_retention  boolean not null default false, -- vendor keeps no prompts or outputs
  trains_on_data  boolean not null default true,  -- assume yes until the contract says no
  data_residency  text not null default 'unknown' check (data_residency in ('us', 'non_us', 'unknown')),
  blocked         boolean not null default false,
  notes           text,
  recorded_by     uuid references people(id),
  recorded_at     timestamptz not null default now()
);
select _org_table('ai_vendors');
create unique index ai_vendors_name on ai_vendors (org_id, lower(name));

-- Every AI request the platform makes: who, which vendor and model, what kind of data, and the answer.
create table ai_use_log (
  id              uuid primary key default gen_random_uuid(),
  at              timestamptz not null default now(),
  person_id       uuid references people(id),
  vendor          text,
  model           text,
  use_case        text,
  action          text,
  data_categories text[] not null default '{}',
  outcome         text not null check (outcome in ('Allowed', 'Denied')),
  reasons         jsonb not null default '[]',
  record_status   text not null default 'unclassified' check (record_status in ('unclassified', 'record', 'not_a_record')),
  classified_by   uuid references people(id),
  classification_note text
);
select _org_table('ai_use_log');
create index ai_use_log_person on ai_use_log (org_id, person_id, at desc);

-- ---------------------------------------------------------------- personal devices and accounts
-- A staff member reports district business found on a personal device or account. Four separate answers
-- (spec §8): is it a record, is the practice prohibited, is it a security or privacy issue, does it need transfer.
create table device_record_reports (
  id                    uuid primary key default gen_random_uuid(),
  person_id             uuid not null references people(id),
  account_type          text not null check (account_type in ('personal_device', 'personal_email', 'personal_messaging',
                                                              'personal_cloud', 'personal_ai', 'personal_social', 'personal_collaboration')),
  description           text not null,
  official_business     boolean not null,
  contains_confidential boolean not null default false,
  is_record             boolean not null,
  prohibited_practice   boolean not null,
  privacy_issue         boolean not null,
  transfer_status       text not null check (transfer_status in ('needed', 'transferred', 'not_needed')),
  transferred_document  uuid references documents(id),
  reported_at           timestamptz not null default now(),
  transferred_at        timestamptz
);
select _org_table('device_record_reports');

-- When someone leaves: return records from personal devices, check holds, close accounts (§§552.004(b), 552.233).
create table departure_checklists (
  id         uuid primary key default gen_random_uuid(),
  person_id  uuid not null references people(id),
  last_day   date,
  items      jsonb not null,
  holds      jsonb not null default '[]',        -- active holds naming this person as custodian
  status     text not null default 'open' check (status in ('open', 'complete')),
  created_at timestamptz not null default now()
);
select _org_table('departure_checklists');

create policy ai_vendors_read on ai_vendors for select to authenticated using ((select current_level()) between 1 and 5);
create policy ai_use_log_read on ai_use_log for select to authenticated
  using (person_id = (select current_person_id()) or (select current_level()) between 4 and 5
         or exists (select 1 from legal_role_holders r where r.person_id = (select current_person_id()) and r.ended_at is null
                    and r.role in ('privacy_officer', 'chief_technology_officer', 'legal_counsel', 'records_management_officer')));
create policy device_record_reports_read on device_record_reports for select to authenticated
  using (person_id = (select current_person_id()) or (select current_level()) between 4 and 5
         or exists (select 1 from legal_role_holders r where r.person_id = (select current_person_id()) and r.ended_at is null
                    and r.role in ('privacy_officer', 'legal_counsel', 'records_management_officer')));
create policy departure_checklists_read on departure_checklists for select to authenticated using ((select current_level()) between 3 and 5);
grant select on ai_vendors, ai_use_log, device_record_reports, departure_checklists to authenticated;

select _legal_hold_guard_on(t) from unnest(array['ai_use_log', 'device_record_reports', 'departure_checklists']::regclass[]) t;

-- ---------------------------------------------------------------- AI functions
create or replace function record_ai_vendor(p_name text, p_dpa text, p_district_hosted boolean, p_zero_retention boolean,
                                            p_trains_on_data boolean, p_residency text, p_notes text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not (exists (select 1 from people where id = me and level = 5)
          or exists (select 1 from org_units where kind = 'chief' and head_person = me)
          or _holds_legal_role(me, 'chief_technology_officer') or _holds_legal_role(me, 'privacy_officer')) then
    return refuse('ai.vendor.record', 'Only a chief, the CTO, the privacy officer or the Superintendent records AI vendor terms.', p_name);
  end if;
  if coalesce(trim(p_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the vendor.'); end if;
  insert into ai_vendors (name, dpa_reference, district_hosted, zero_retention, trains_on_data, data_residency, notes, recorded_by)
  values (p_name, p_dpa, p_district_hosted, p_zero_retention, p_trains_on_data, p_residency, p_notes, me)
  on conflict (org_id, lower(name)) do update set dpa_reference = excluded.dpa_reference, district_hosted = excluded.district_hosted,
    zero_retention = excluded.zero_retention, trains_on_data = excluded.trains_on_data, data_residency = excluded.data_residency,
    notes = excluded.notes, recorded_by = me, recorded_at = now();
  perform write_audit('ai.vendor.record', 'Allowed', format('%s hosted=%s zero_retention=%s trains=%s residency=%s', p_name, p_district_hosted, p_zero_retention, p_trains_on_data, p_residency));
  return jsonb_build_object('allowed', true,
    'note', 'Terms recorded. Approving the vendor is a district policy decision: propose a change to ai.approved_vendors.');
exception when check_violation then
  return jsonb_build_object('allowed', false, 'reason', 'Data residency is us, non_us or unknown.');
end $$;

-- The check every AI call goes through, server side, before any model is called. Logs the answer.
create or replace function ai_check(p_vendor text, p_model text, p_use_case text, p_action text, p_data_categories text[] default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := current_person_id(); v ai_vendors; reasons text[] := '{}'; bad text[];
  forbidden jsonb := '{"authorize_destruction":"SG-03","release_hold":"SG-03","place_hold":"spec §9","override_retention":"SG-08",
                       "change_confidentiality":"spec §9","alter_parent_access":"spec §10","approve_disclosure":"spec §9",
                       "approve_legal_change":"SG-03","interpret_court_order":"spec §10"}';
  cats text[] := coalesce(p_data_categories, '{}');
begin
  if me is null or (select current_level()) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reasons', jsonb_build_array('AI runs only for signed-in district staff.'));
  end if;
  if forbidden ? p_action then
    reasons := array_append(reasons, format('AI may not %s (%s). It can suggest; a person decides.', replace(p_action, '_', ' '), forbidden ->> p_action));
  end if;
  select * into v from ai_vendors where lower(name) = lower(p_vendor);
  if not (legal_value('ai.approved_vendors') ? p_vendor) or v.id is null or v.blocked then
    reasons := array_append(reasons, format('Vendor "%s" isn''t approved by the district (ai.approved_vendors).', p_vendor));
  end if;
  if jsonb_array_length(coalesce(legal_value('ai.approved_models'), '[]')) > 0 and not (legal_value('ai.approved_models') ? p_model) then
    reasons := array_append(reasons, format('Model "%s" isn''t approved (ai.approved_models).', p_model));
  end if;
  if not (legal_value('ai.approved_use_cases') ? p_use_case) then
    reasons := array_append(reasons, format('"%s" isn''t an approved AI use (ai.approved_use_cases).', p_use_case));
  end if;
  bad := array(select c from unnest(cats) c where legal_value('ai.prohibited_data') ? c);
  if cardinality(bad) > 0 then
    reasons := array_append(reasons, format('These data categories may never be sent to AI: %s (ai.prohibited_data).', array_to_string(bad, ', ')));
  end if;
  if v.id is not null and cardinality(cats) > 0 then
    if 'student_pii' = any (cats) and legal_value('ai.student_data') #>> '{}' = 'district_hosted_only' and not v.district_hosted then
      reasons := array_append(reasons, 'Student information may only go to a district-hosted model (ai.student_data).');
    end if;
    if v.trains_on_data and not (legal_value('ai.training_permitted'))::boolean then
      reasons := array_append(reasons, 'This vendor may train on district data, which the district doesn''t permit (ai.training_permitted).');
    end if;
    if legal_value('ai.vendor_retention') #>> '{}' = 'none' and not v.zero_retention and not v.district_hosted then
      reasons := array_append(reasons, 'This vendor keeps prompts or outputs, which the district doesn''t allow (ai.vendor_retention).');
    end if;
    if legal_value('ai.data_residency') #>> '{}' = 'us_only' and v.data_residency <> 'us' and not v.district_hosted then
      reasons := array_append(reasons, 'District data must stay in the United States (ai.data_residency).');
    end if;
  end if;
  insert into ai_use_log (person_id, vendor, model, use_case, action, data_categories, outcome, reasons)
  values (me, p_vendor, p_model, p_use_case, p_action, cats, case when cardinality(reasons) = 0 then 'Allowed' else 'Denied' end, to_jsonb(reasons));
  return jsonb_build_object('allowed', cardinality(reasons) = 0, 'reasons', to_jsonb(reasons),
                            'human_review', legal_value('ai.human_review'),
                            'note', 'AI output is a draft. Prompts and outputs are classified by content (R-TX-AI-001); until classified they are kept.');
end $$;

-- AI recommendations must cite: rule ids, sources, a confidence indicator, and whether it is a verified rule
-- or an interpretation (spec §9). Returns what's missing; empty means it may be shown.
create or replace function validate_ai_recommendation(p_rec jsonb) returns text[]
language sql immutable as $$
  select array(select format('missing %s', k) from unnest(array['rule_ids', 'source_citations', 'confidence', 'verified_or_interpretation']) k
               where coalesce(p_rec -> k, 'null'::jsonb) in ('null'::jsonb, '[]'::jsonb, '""'::jsonb))
$$;

-- A person decides whether an AI interaction is a record, using the district's factors (ai.record_classification_policy).
create or replace function classify_ai_interaction(p_log uuid, p_is_record boolean, p_note text, p_series text[] default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); l ai_use_log; res jsonb;
begin
  select * into l from ai_use_log where id = p_log for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such AI interaction.'); end if;
  if not (l.person_id = me or _holds_legal_role(me, 'records_management_officer') or _holds_legal_role(me, 'privacy_officer')) then
    return refuse('ai.interaction.classify', 'Only the person who used AI, the RMO or the privacy officer classifies it.', p_log::text);
  end if;
  if coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why, using the district''s factors: purpose, content, official function, whether it documents a decision, was adopted or distributed, supports a transaction, or contains protected information.');
  end if;
  if p_is_record then
    if cardinality(coalesce(p_series, '{}')) = 0 then return jsonb_build_object('allowed', false, 'reason', 'A record needs a retention series.'); end if;
    res := classify_record('ai_use_log', p_log::text, p_series, jsonb_build_object('created', l.at::date));
    if not (res ->> 'allowed')::boolean then return res; end if;
  end if;
  update ai_use_log set record_status = case when p_is_record then 'record' else 'not_a_record' end, classified_by = me, classification_note = p_note
   where id = p_log;
  perform write_audit('ai.interaction.classify', 'Allowed', format('%s → %s', p_log, case when p_is_record then 'record' else 'not a record' end));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- personal devices
create or replace function report_device_record(p_account_type text, p_description text, p_official_business boolean,
                                                p_contains_confidential boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := current_person_id(); setting text; prohibited boolean; rid uuid;
begin
  if (select current_level()) not between 1 and 5 then return refuse('devices.report', 'Only district staff report device records.', p_account_type); end if;
  setting := case p_account_type when 'personal_email' then 'devices.personal_email_allowed'
                                 when 'personal_messaging' then 'devices.personal_messaging_allowed'
                                 when 'personal_device' then 'devices.personal_devices_allowed' end;
  prohibited := case
    when p_account_type = 'personal_cloud' then coalesce((legal_value('devices.personal_cloud_prohibited'))::boolean, true)
    when p_account_type = 'personal_ai' then true   -- personal AI accounts are never approved district tools (ai.approved_vendors lists vendors, not personal accounts)
    when setting is not null then not coalesce((legal_value(setting))::boolean, false)
    else false end;
  if coalesce(trim(p_description), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Describe what it is (who, when, what about).'); end if;
  insert into device_record_reports (person_id, account_type, description, official_business, contains_confidential,
                                     is_record, prohibited_practice, privacy_issue, transfer_status)
  values (me, p_account_type, p_description, p_official_business, coalesce(p_contains_confidential, false),
          p_official_business, prohibited, prohibited and coalesce(p_contains_confidential, false),
          case when p_official_business then 'needed' else 'not_needed' end)
  returning id into rid;
  perform write_audit('devices.report', 'Allowed', format('%s %s record=%s prohibited=%s', rid, p_account_type, p_official_business, prohibited));
  return jsonb_build_object('allowed', true, 'id', rid,
    'is_record', p_official_business,
    'must_preserve', p_official_business,
    'prohibited_practice', prohibited,
    'security_or_privacy_issue', prohibited and coalesce(p_contains_confidential, false),
    'transfer_required', p_official_business,
    'guidance', case when p_official_business
      then 'Forward it to your district account or upload it here. Don''t delete your copy until the district tells you (Gov''t Code §552.004(b)).'
      else 'Personal content isn''t a district record. Nothing to do.' end);
exception when check_violation then
  return jsonb_build_object('allowed', false, 'reason', 'Unknown account type.');
end $$;

create or replace function record_device_transfer(p_report uuid, p_document uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  update device_record_reports set transfer_status = 'transferred', transferred_document = p_document, transferred_at = now()
   where id = p_report and person_id = current_person_id() and transfer_status = 'needed';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No transfer is pending on your report.'); end if;
  perform write_audit('devices.transfer', 'Allowed', format('%s → document %s', p_report, p_document));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- departure checklist on separation
create or replace function _departure_checklist() returns trigger
language plpgsql security definer set search_path = public as $$
declare holds jsonb;
begin
  if new.status = 'Terminated' and old.status is distinct from 'Terminated' then
    select coalesce(jsonb_agg(jsonb_build_object('hold_no', h.hold_no, 'matter_name', h.matter_name)), '[]') into holds
      from legal_holds h where h.status = 'active' and (h.scope -> 'custodians') ? new.person::text;
    insert into departure_checklists (person_id, last_day, items, holds) values (new.person, new.last_day, jsonb_build_array(
      jsonb_build_object('item', 'Forward or preserve district records on personal devices and accounts', 'authority', 'Gov''t Code §552.004(b)', 'done', false),
      jsonb_build_object('item', 'Return district records; no property right in public information', 'authority', 'Gov''t Code §552.233', 'done', false),
      jsonb_build_object('item', 'Resolve open device record transfers', 'open', (select count(*) from device_record_reports where person_id = new.person and transfer_status = 'needed'), 'done', false),
      jsonb_build_object('item', 'Check legal holds before closing accounts or wiping devices', 'authority', 'Local Gov''t Code §202.002', 'done', jsonb_array_length(holds) = 0),
      jsonb_build_object('item', 'Close accounts and recover devices after the records check', 'authority', 'devices.departure_procedure', 'done', false)),
      holds);
  end if;
  return new;
end $$;
create trigger departure_checklist after update of status on hr_employees for each row execute function _departure_checklist();

revoke all on function record_ai_vendor(text, text, boolean, boolean, boolean, text, text), ai_check(text, text, text, text, text[]),
  classify_ai_interaction(uuid, boolean, text, text[]), report_device_record(text, text, boolean, boolean),
  record_device_transfer(uuid, uuid), _departure_checklist() from public, anon;
grant execute on function record_ai_vendor(text, text, boolean, boolean, boolean, text, text), ai_check(text, text, text, text, text[]),
  validate_ai_recommendation(jsonb), classify_ai_interaction(uuid, boolean, text, text[]), report_device_record(text, text, boolean, boolean),
  record_device_transfer(uuid, uuid) to authenticated;
revoke all on function validate_ai_recommendation(jsonb) from anon;

select _hand_functions_to_app();
