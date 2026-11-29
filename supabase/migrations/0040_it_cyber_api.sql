-- Applied to the dev project on 2026-11-28 as migration 20261128205342_it_cyber_api.

create or replace function cyber_overview() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare cur jsonb; last cyber_audit_runs; s cyber_settings; o uuid := current_org();
begin
  if not _cy_can_view() then return refuse('technology.cyber.view', 'The cybersecurity dashboard needs "See cybersecurity compliance".', null); end if;
  perform _cy_seed_catalog(o);
  select * into s from cyber_settings where org_id = o;
  select * into last from cyber_audit_runs order by run_at desc limit 1;
  cur := _cy_audit(false);   -- live view of right now; the saved runs are the audit history
  return jsonb_build_object('allowed', true, 'can_manage', _cy_can_manage(),
    'live', cur,
    'last_run', case when last.id is null then null else jsonb_build_object('id', last.id, 'run_at', last.run_at, 'score', last.score,
       'required_met', last.required_met, 'required_total', last.required_total, 'best_met', last.best_met, 'best_total', last.best_total,
       'by', (select full_name from people where id = last.run_by)) end,
    'history', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'run_at', run_at, 'score', score, 'required_met', required_met, 'required_total', required_total) order by run_at), '[]')
                from (select * from cyber_audit_runs order by run_at desc limit 12) h),
    'settings', jsonb_build_object('coordinator', s.coordinator, 'coordinator_name', (select full_name from people where id = s.coordinator),
       'designated_on', s.coordinator_designated_on, 'staff_target_pct', s.staff_target_pct, 'staff_frequency_months', s.staff_frequency_months, 'erate', s.erate),
    'training_year', jsonb_build_object('start', _cy_ty_end(current_date) - 364, 'end', _cy_ty_end(current_date)),
    'incidents', (select coalesce(jsonb_agg(to_jsonb(i) - 'org_id' order by detected_at desc), '[]') from cyber_incidents i),
    'apps', (select coalesce(jsonb_agg(to_jsonb(a) - 'org_id' order by name), '[]') from cyber_apps a),
    'prohibited', (select coalesce(jsonb_agg(to_jsonb(p) - 'org_id' order by found_on desc), '[]') from cyber_prohibited p),
    'training', (select coalesce(jsonb_agg(to_jsonb(t) - 'org_id' order by group_kind, name, course_kind, completed_on desc), '[]') from cyber_training t),
    'staff_training', (select to_jsonb(x) - 'org_id' from cyber_staff_training x order by as_of desc limit 1),
    'metrics', (select coalesce(jsonb_object_agg(key, jsonb_build_object('value', value, 'text', text_value, 'as_of', as_of, 'source', source)), '{}') from cyber_metrics));
end $$;

create or replace function cyber_audit_run(p_id uuid) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare r cyber_audit_runs;
begin
  if not _cy_can_view() then return refuse('technology.cyber.view', 'Audit history needs "See cybersecurity compliance".', p_id::text); end if;
  select * into r from cyber_audit_runs where id = p_id;
  return jsonb_build_object('allowed', true, 'id', r.id, 'run_at', r.run_at, 'score', r.score, 'required_met', r.required_met, 'required_total', r.required_total,
    'best_met', r.best_met, 'best_total', r.best_total, 'by', (select full_name from people where id = r.run_by), 'results', r.results);
end $$;

create or replace function cyber_record_evidence(p_requirement uuid, p_title text, p_effective date, p_expires date default null, p_link text default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); new_id uuid;
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Recording evidence needs "Manage cybersecurity compliance".', p_requirement::text); end if;
  if coalesce(trim(p_title), '') = '' or p_effective is null then raise exception 'Give the evidence a title and a date.'; end if;
  if p_effective > current_date then raise exception 'The date can''t be in the future.'; end if;
  insert into cyber_evidence (requirement, title, effective_on, expires_on, link, note, recorded_by)
  values (p_requirement, trim(p_title), p_effective, p_expires, nullif(trim(p_link), ''), nullif(trim(p_note), ''), me) returning id into new_id;
  perform write_audit('technology.cyber.evidence', 'Allowed', p_requirement::text);
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;

create or replace function cyber_set_applies(p_requirement uuid, p_applies boolean, p_reason text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare req cyber_requirements;
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Changing what applies needs "Manage cybersecurity compliance".', p_requirement::text); end if;
  select * into req from cyber_requirements where id = p_requirement;
  if not p_applies and req.source in ('Texas law','Federal law') and coalesce(trim(p_reason), '') = '' then
    raise exception 'This is required by law. Give the reason it doesn''t apply to the district.';
  end if;
  update cyber_requirements set applies = p_applies, na_reason = case when p_applies then null else trim(p_reason) end where id = p_requirement;
  perform write_audit('technology.cyber.applies', 'Allowed', p_requirement::text || ' ' || p_applies::text);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function cyber_save_settings(p_coordinator uuid, p_designated_on date, p_staff_target_pct int, p_staff_frequency_months int, p_erate boolean)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Changing settings needs "Manage cybersecurity compliance".', null); end if;
  perform _cy_seed_catalog(current_org());
  update cyber_settings set coordinator = p_coordinator, coordinator_designated_on = p_designated_on, staff_target_pct = p_staff_target_pct,
    staff_frequency_months = p_staff_frequency_months, erate = p_erate where org_id = current_org();
  perform write_audit('technology.cyber.settings', 'Allowed', coalesce(p_coordinator::text, ''));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function cyber_record_training(p_group text, p_name text, p_course text, p_completed date, p_program text default null, p_person uuid default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Recording training needs "Manage cybersecurity compliance".', null); end if;
  if p_completed > current_date then raise exception 'The completion date can''t be in the future.'; end if;
  insert into cyber_training (person, name, group_kind, course_kind, program, completed_on) values (p_person, trim(p_name), p_group, p_course, nullif(trim(p_program), ''), p_completed);
  perform write_audit('technology.cyber.training', 'Allowed', p_group || ' ' || p_name || ' ' || p_course);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function cyber_update_staff_training(p_required int, p_completed int, p_source text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Updating staff training needs "Manage cybersecurity compliance".', null); end if;
  if p_completed > p_required then raise exception 'Completed can''t be more than required.'; end if;
  insert into cyber_staff_training (as_of, required, completed, source) values (current_date, p_required, p_completed, nullif(trim(p_source), ''));
  perform write_audit('technology.cyber.staff_training', 'Allowed', p_completed || '/' || p_required);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function cyber_save_metric(p_key text, p_value numeric, p_text text default null, p_as_of date default current_date, p_source text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Updating safeguards needs "Manage cybersecurity compliance".', p_key); end if;
  if p_key not in ('mfa_pct','edr_pct','local_admin_pct','filter_coverage_pct','dmarc_policy','restore_test_on','offline_backup','kev_overdue') then raise exception 'Unknown measure.'; end if;
  insert into cyber_metrics (key, value, text_value, as_of, source) values (p_key, p_value, p_text, coalesce(p_as_of, current_date), nullif(trim(p_source), ''))
  on conflict (org_id, key) do update set value = excluded.value, text_value = excluded.text_value, as_of = excluded.as_of, source = excluded.source;
  perform write_audit('technology.cyber.metric', 'Allowed', p_key);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function cyber_log_incident(p_title text, p_kind text, p_detected timestamptz, p_student_data boolean, p_texans int, p_summary text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare ref text; new_id uuid; me uuid := current_person_id();
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Logging incidents needs "Manage cybersecurity compliance".', null); end if;
  if p_detected > now() + interval '5 minutes' then raise exception 'Discovery time can''t be in the future.'; end if;
  ref := 'CI-' || to_char(p_detected, 'YYYY') || '-' || lpad(((select count(*) from cyber_incidents where to_char(detected_at, 'YYYY') = to_char(p_detected, 'YYYY')) + 1)::text, 2, '0');
  insert into cyber_incidents (ref, title, kind, summary, detected_at, student_data, texans_affected, logged_by)
  values (ref, trim(p_title), p_kind, nullif(trim(p_summary), ''), p_detected, p_student_data, greatest(coalesce(p_texans, 0), 0), me) returning id into new_id;
  perform write_audit('technology.cyber.incident', 'Allowed', ref);
  return jsonb_build_object('allowed', true, 'id', new_id, 'ref', ref, 'report_by', p_detected + interval '48 hours');
end $$;

create or replace function cyber_incident_step(p_id uuid, p_step text, p_at timestamptz default now())
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare i cyber_incidents;
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Updating incidents needs "Manage cybersecurity compliance".', p_id::text); end if;
  select * into i from cyber_incidents where id = p_id;
  if i.id is null then raise exception 'Incident not found.'; end if;
  if p_at > now() + interval '5 minutes' then raise exception 'The time can''t be in the future.'; end if;
  if p_at < i.detected_at then raise exception 'The time can''t be before the incident was discovered.'; end if;
  if p_step = 'final' and i.recovered_at is null then raise exception 'Record recovery first; the final report follows recovery.'; end if;
  update cyber_incidents set
    txcc_reported_at = case when p_step = 'txcc' then p_at else txcc_reported_at end,
    tea_reported_at = case when p_step = 'tea' or (p_step = 'txcc' and i.student_data and tea_reported_at is null) then p_at else tea_reported_at end,
    recovered_at = case when p_step = 'recovered' then p_at else recovered_at end,
    txcc_final_at = case when p_step = 'final' then p_at else txcc_final_at end,
    parents_notified_at = case when p_step = 'parents' then p_at else parents_notified_at end,
    ag_notified_at = case when p_step = 'ag' then p_at else ag_notified_at end,
    individuals_notified_at = case when p_step = 'individuals' then p_at else individuals_notified_at end,
    closed_at = case when p_step = 'closed' then p_at else closed_at end
  where id = p_id;
  perform write_audit('technology.cyber.incident_step', 'Allowed', i.ref || ' ' || p_step);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function cyber_save_app(p_id uuid, p_name text, p_vendor text, p_used_by text, p_student_data boolean, p_dpa_signed date, p_dpa_expires date,
  p_consent_required boolean, p_consent_on_file boolean, p_status text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare new_id uuid := p_id;
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Changing the app list needs "Manage cybersecurity compliance".', coalesce(p_id::text, p_name)); end if;
  if p_status = 'Approved' and p_student_data and p_dpa_signed is null then
    raise exception 'An app that receives student data can''t be approved without a signed privacy agreement. Save it as "Pending review" until it is signed.';
  end if;
  if p_id is null then
    insert into cyber_apps (name, vendor, used_by, student_data, dpa_signed_on, dpa_expires_on, consent_required, consent_on_file, status)
    values (trim(p_name), nullif(trim(p_vendor), ''), p_used_by, p_student_data, p_dpa_signed, p_dpa_expires, p_consent_required, p_consent_on_file, p_status) returning id into new_id;
  else
    update cyber_apps set name = trim(p_name), vendor = nullif(trim(p_vendor), ''), used_by = p_used_by, student_data = p_student_data, dpa_signed_on = p_dpa_signed,
      dpa_expires_on = p_dpa_expires, consent_required = p_consent_required, consent_on_file = p_consent_on_file, status = p_status where id = p_id;
  end if;
  perform write_audit('technology.cyber.app', 'Allowed', p_name);
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;

create or replace function cyber_clear_prohibited(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not (_cy_can_manage() or has_capability(current_person_id(), 'technology.network.manage')) then
    return refuse('technology.cyber.manage', 'Clearing a finding needs "Manage cybersecurity compliance" or "Manage network devices".', p_id::text); end if;
  update cyber_prohibited set cleared_on = current_date, note = coalesce(nullif(trim(p_note), ''), note) where id = p_id;
  perform write_audit('technology.cyber.prohibited_cleared', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

revoke select on cyber_settings, cyber_requirements, cyber_evidence, cyber_training, cyber_staff_training, cyber_incidents, cyber_apps, cyber_prohibited, cyber_metrics, cyber_audit_runs from authenticated;
select _hand_functions_to_app();
