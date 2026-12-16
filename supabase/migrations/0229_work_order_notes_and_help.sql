-- Work orders on the phone, part two (docs/work-orders/2026-12-15-app-native-2.md).
-- 1. Closing a work order needs a note that says what was done. The phone already asks for one; now the server does
--    too, so no screen and no voice command can close a work order with nothing written on it.
-- 2. The district's own AI key: kept encrypted with the district's key (sis_encrypt), one per district, set only by a
--    chief, the CTO, the privacy officer or the Superintendent, and never shown again or handed to any signed-in
--    person. Only the wo-help service reads it, with the service key, for the district the signed-in person is in.
-- 3. The help chat on a work order: wo_help_input decides, as the signed-in person, whether they may ask about this
--    work order, whether a model may be used (their own key if the district allows personal keys, otherwise the
--    district's key under the district's AI policy, ai_check), and what the model may be told about the work order.

-- ---------------------------------------------------------------- 1. A note before closing
create or replace function update_work_order(p_id text, p_status text default null, p_assign_to uuid default null,
  p_note text default null, p_priority text default null, p_estimated_cost numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); is_mgr boolean;
begin
  select * into w from work_orders where id = p_id for update;
  if not found then raise exception 'No work order %', p_id; end if;
  if w.status = 'Completed' then
    return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.');
  end if;
  is_mgr := person_rank(me, dept_for('facilities')) >= 3 or chief_over(me, dept_for('facilities'));
  if not is_mgr and (w.assigned_to is distinct from me or p_assign_to is not null or p_priority is not null) then
    return refuse('facilities.work_order.update', 'Only the assignee or a Facilities manager can change this work order. Priority and assignment are a manager''s call.', p_id);
  end if;
  -- Whoever closes it says what was done, typed or spoken, so the next person to read it knows.
  if p_status = 'Completed' and nullif(trim(coalesce(p_note, w.note, '')), '') is null then
    return refuse('facilities.work_order.update', 'Add a note that says what was done before you close ' || p_id || '.', p_id);
  end if;
  update work_orders set
    status = coalesce(p_status, case when p_assign_to is not null and w.status = 'Open' then 'Dispatched' else w.status end),
    assigned_to = coalesce(p_assign_to, w.assigned_to),
    note = coalesce(p_note, w.note),
    priority = coalesce(p_priority, w.priority),
    prev_priority = case when p_priority is not null and p_priority <> w.priority then w.priority else w.prev_priority end,
    estimated_cost = coalesce(p_estimated_cost, w.estimated_cost),
    completed_at = case when p_status = 'Completed' then now() else w.completed_at end
    where id = p_id;
  if p_status = 'Completed' then
    if w.kind = 'Preventive' and w.asset is not null then
      update asset_details set last_pm = current_date, next_pm = current_date + pm_interval_days
        where asset = w.asset and pm_interval_days is not null;
    end if;
    perform _publish('facilities.work_order.completed', jsonb_build_object('work_order', p_id, 'kind', w.kind), w.trace);
  end if;
  perform write_audit('facilities.work_order.update', 'Allowed', concat_ws('; ', p_id, p_status, p_priority, p_assign_to::text));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- 2. The district's AI key
create table ai_district_keys (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  provider text not null check (provider in ('anthropic', 'openai')),
  model text not null,
  key_cipher bytea not null,
  last4 text not null,
  set_by uuid references people(id),
  set_at timestamptz not null default now(),
  used_at timestamptz,
  primary key (org_id)
);
select _org_table('ai_district_keys');
revoke all on ai_district_keys from public, anon, authenticated;

-- The same people who record AI vendor terms (ai_vendor_record, 0072).
create or replace function _ai_key_keeper(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p is not null and (exists (select 1 from people where id = p and level = 5)
          or exists (select 1 from org_units where kind = 'chief' and head_person = p)
          or _holds_legal_role(p, 'chief_technology_officer') or _holds_legal_role(p, 'privacy_officer'))
$$;
revoke all on function _ai_key_keeper(uuid) from public, anon, authenticated;

-- What any staff member may know: whether the district has a key, whose model, and its last four characters.
create or replace function ai_district_key_status() returns jsonb language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or coalesce(current_level(), 6) = 6
    then jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.')
    else jsonb_build_object('allowed', true, 'has_key', k.org_id is not null, 'provider', k.provider, 'model', k.model,
      'last4', k.last4, 'set_at', k.set_at, 'used_at', k.used_at, 'may_set', _ai_key_keeper(current_person_id()),
      'says', 'The district''s key is stored encrypted and is never shown again. It is used only for help on a work order, under the district''s AI policy.')
    end
    from (select 1) one left join ai_district_keys k on k.org_id = current_org()
$$;

create or replace function ai_district_key_save(p_provider text, p_model text, p_key text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); k text := trim(coalesce(p_key, ''));
begin
  if not _ai_key_keeper(me) then
    return refuse('ai.district_key', 'Only a chief, the CTO, the privacy officer or the Superintendent sets the district''s AI key.');
  end if;
  if p_provider not in ('anthropic', 'openai') then return refuse('ai.district_key', 'Choose Anthropic (Claude) or OpenAI (ChatGPT).'); end if;
  if length(trim(coalesce(p_model, ''))) < 2 then return refuse('ai.district_key', 'Name the model, as the provider spells it.'); end if;
  if length(k) < 20 or length(k) > 400 or k ~ '\s' then return refuse('ai.district_key', 'That does not look like an API key.'); end if;
  insert into ai_district_keys (provider, model, key_cipher, last4, set_by)
  values (p_provider, left(trim(p_model), 120), sis_encrypt(k), right(k, 4), me)
  on conflict (org_id) do update set provider = excluded.provider, model = excluded.model, key_cipher = excluded.key_cipher,
    last4 = excluded.last4, set_by = excluded.set_by, set_at = now(), used_at = null;
  perform _ai_audit('ai.district_key.set', format('%s, %s, ending %s', p_provider, left(trim(p_model), 120), right(k, 4)));
  return ai_district_key_status();
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return refuse('ai.district_key', 'The district''s encryption key is not set up, so no key can be stored. The System Architect sets it (vault secret k12_sis_key).'); end if;
  raise;
end $$;

create or replace function ai_district_key_remove() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _ai_key_keeper(current_person_id()) then
    return refuse('ai.district_key', 'Only a chief, the CTO, the privacy officer or the Superintendent removes the district''s AI key.');
  end if;
  if exists (select 1 from ai_district_keys where org_id = current_org()) then
    delete from ai_district_keys where org_id = current_org();
    perform _ai_audit('ai.district_key.removed', 'Removed.');
  end if;
  return ai_district_key_status();
end $$;

-- For the wo-help service only, with the service key, after wo_help_input said yes for this district. No browser
-- role can call it.
create or replace function wo_help_key(p_org uuid) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare k ai_district_keys;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into k from ai_district_keys where org_id = p_org;
  if k.org_id is null then return null; end if;
  update ai_district_keys set used_at = now() where org_id = p_org;
  insert into audit_log (actor, action, outcome, detail) values (null, 'ai.district_key.used', 'Allowed', format('%s, %s, work order help', k.provider, k.model));
  return jsonb_build_object('provider', k.provider, 'model', k.model, 'key', pgp_sym_decrypt(k.key_cipher, _sis_key()));
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return jsonb_build_object('error', 'sis_key_missing'); end if;
  raise;
end $$;

-- The re-encrypt list (0212) knows every sealed column; the district key is one more.
create or replace function _sis_encrypted_columns() returns table (tbl text, col text) language sql immutable set search_path = public as $$
  values ('discipline_incidents', 'narrative_enc'), ('discipline_students', 'statement_enc'), ('discipline_actions', 'notes_enc'),
         ('restraint_log', 'description_enc'), ('program_cases', 'referral_reason_enc'), ('program_events', 'notes_enc'),
         ('program_plans', 'present_levels_enc'), ('program_plans', 'meeting_notes_enc'),
         ('plan_goals', 'area_enc'), ('plan_goals', 'goal_enc'), ('plan_goals', 'measure_enc'), ('plan_goals', 'baseline_enc'),
         ('plan_goal_progress', 'note_enc'), ('plan_services', 'service_enc'), ('plan_accommodations', 'text_enc'),
         ('ai_personal_keys', 'key_cipher'), ('sig_seal_identities', 'key_cipher'), ('ai_district_keys', 'key_cipher')
$$;
revoke all on function _sis_encrypted_columns() from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. Help on a work order
-- Who may ask: the person it is assigned to, a Facilities manager, or anyone on Facilities staff. Which model:
-- p_personal says the person's own key (allowed only when the district allows personal keys, and only the model they
-- saved); otherwise the district's key, which must be the vendor and model the district approved (ai_check, use
-- 'drafting'). What the model is told: the work order's facts and its equipment, never who asked for it.
create or replace function wo_help_input(p_id text, p_vendor text default null, p_model text default null, p_personal boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); w work_orders; mgr boolean; chk jsonb; own boolean; dk ai_district_keys;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to ask for help.');
  end if;
  select * into w from work_orders where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No work order ' || coalesce(p_id, '') || '.'); end if;
  mgr := _facilities_manager(me);
  if not (mgr or w.assigned_to = me or person_rank(me, dept_for('facilities')) >= 1) then
    return refuse('facilities.work_order.help', 'Help is for the person working this work order and the Facilities team.', p_id);
  end if;
  if coalesce(p_personal, false) then
    own := _ai_personal_on() and exists (select 1 from ai_personal_keys k where k.person = me and k.model = p_model
                                          and k.provider in ('anthropic', 'openai') and k.base_url is null);
    if not own then
      return refuse('facilities.work_order.help', 'Your own key can''t be used here: your district has turned personal keys off, or your key points at a server other than OpenAI''s or Anthropic''s.', p_id);
    end if;
  else
    select * into dk from ai_district_keys where org_id = current_org();
    if dk.org_id is null then
      return jsonb_build_object('allowed', false, 'set_up', true,
        'reason', 'Help chat isn''t set up yet. The district saves its ChatGPT or Claude key, or you add your own key in Settings.');
    end if;
    if dk.model is distinct from p_model or p_vendor is distinct from (case dk.provider when 'anthropic' then 'Anthropic' else 'OpenAI' end) then
      return refuse('facilities.work_order.help', 'The model asked for is not the district''s.', p_id);
    end if;
    chk := ai_check(p_vendor, p_model, 'drafting', 'troubleshoot', '{}');
    if not (chk ->> 'allowed')::boolean then
      return jsonb_build_object('allowed', false, 'reason', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x));
    end if;
  end if;
  perform write_audit('facilities.work_order.help', 'Allowed', concat_ws('; ', p_id, p_vendor, p_model, case when own then 'own key' end));
  return jsonb_build_object('allowed', true, 'org', current_org(), 'own_key', coalesce(own, false),
    'input', jsonb_build_object(
      'id', w.id, 'title', w.title, 'detail', left(coalesce(w.detail, ''), 2000), 'kind', w.kind,
      'category', coalesce(w.category, ''), 'priority', w.priority, 'status', w.status, 'note', left(coalesce(w.note, ''), 2000),
      'room', coalesce(w.room, ''),
      'campus', (select l.name from records l where l.id = w.location),
      'equipment', (select jsonb_strip_nulls(jsonb_build_object('name', a.name, 'category', d.category, 'make', d.make, 'model', d.model,
                                                                 'last_pm', d.last_pm))
                      from records a left join asset_details d on d.asset = a.id where a.id = w.asset),
      'parts_used', (select coalesce(jsonb_agg(i.name order by p.issued_at), '[]') from work_order_parts p join records i on i.id = p.item
                      where p.work_order = w.id)));
end $$;

grant execute on function ai_district_key_status(), ai_district_key_save(text, text, text), ai_district_key_remove(),
  wo_help_input(text, text, text, boolean) to authenticated;
revoke execute on function ai_district_key_status(), ai_district_key_save(text, text, text), ai_district_key_remove(),
  wo_help_input(text, text, text, boolean) from public, anon;
revoke all on function wo_help_key(uuid) from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function wo_help_key(uuid) to service_role;
  end if;
end $$;

select _hand_functions_to_app();
