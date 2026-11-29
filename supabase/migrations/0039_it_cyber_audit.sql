-- Applied to the dev project on 2026-11-28 as migration 20261128205253_it_cyber_audit.

create or replace function _cy_can_view() returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'technology.cyber.view') or has_capability(current_person_id(), 'technology.cyber.manage') $$;
create or replace function _cy_can_manage() returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'technology.cyber.manage') $$;
create or replace function _cy_ty_end(d date) returns date language sql immutable as $$
  select make_date(extract(year from d)::int + case when extract(month from d) >= 9 then 1 else 0 end, 8, 31) $$;
create or replace function _cy_sy_start(d date) returns date language sql immutable as $$
  select make_date(extract(year from d)::int - case when extract(month from d) >= 8 then 0 else 1 end, 8, 1) $$;
create or replace function _cy_add_bizdays(t timestamptz, n int) returns date language plpgsql immutable as $$
declare d date := t::date; k int := 0;
begin
  while k < n loop d := d + 1; if extract(isodow from d) < 6 then k := k + 1; end if; end loop;
  return d;
end $$;
create or replace function _cy_hours(a timestamptz, b timestamptz) returns numeric language sql immutable as $$
  select round(extract(epoch from (b - a)) / 3600.0, 1) $$;

-- Evaluate every requirement against the district's records and save the result as an audit run
create or replace function _cy_audit(p_save boolean) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  today date := current_date; o uuid := current_org(); s cyber_settings; r cyber_requirements; e record;
  st text; det text; due date; ev jsonb; items jsonb := '[]'; tyend date := _cy_ty_end(current_date); prev_tyend date;
  n int; m int; x numeric; t text; v record; names text; coord_name text; days int;
  req_met numeric := 0; req_tot int := 0; best_met numeric := 0; best_tot int := 0; req_ok int := 0; best_ok int := 0; score numeric; run_id uuid;
begin
  perform _cy_seed_catalog(o);
  select * into s from cyber_settings where org_id = o;
  prev_tyend := (tyend - interval '1 year')::date;
  select full_name into coord_name from people where id = s.coordinator;
  for r in select * from cyber_requirements where org_id = o order by sort loop
    st := 'Met'; det := null; due := null; ev := '[]';
    select coalesce(jsonb_agg(jsonb_build_object('title', title, 'on', effective_on, 'expires', expires_on, 'link', link) order by effective_on desc), '[]') into ev
      from (select * from cyber_evidence where requirement = r.id order by effective_on desc limit 3) z;
    select * into e from cyber_evidence where requirement = r.id order by effective_on desc limit 1;
    if not r.applies then
      st := 'N/A'; det := coalesce(r.na_reason, 'Marked as not applying to this district.');
    elsif r.check_key = 'coordinator' then
      if s.coordinator is null then st := 'Not met'; det := 'No coordinator is on record.';
      elsif not exists (select 1 from people where id = s.coordinator and active) then st := 'Not met'; det := coord_name || ' is no longer active. Designate a new coordinator.';
      else det := coord_name || ', designated ' || to_char(s.coordinator_designated_on, 'FMMon FMDD, YYYY') || '.'; end if;
    elsif r.check_key in ('policy') then
      if e is null then st := 'Not met'; det := 'No adopted policy on record.';
      elsif e.effective_on < today - 365 then st := 'At risk'; due := today; det := 'Adopted or last reviewed ' || to_char(e.effective_on, 'FMMon FMDD, YYYY') || ', more than a year ago. The policy exists, but it is due for review.';
      else det := 'Last reviewed ' || to_char(e.effective_on, 'FMMon FMDD, YYYY') || '. Next review by ' || to_char(e.effective_on + 365, 'FMMon FMDD, YYYY') || '.'; due := e.effective_on + 365; end if;
    elsif r.check_key in ('tcf_align','covered_policy','cipa_policy','device_rules') then
      if r.check_key = 'cipa_policy' and not s.erate then st := 'N/A'; det := 'The district does not take E-Rate discounts for internet access or internal connections.';
      elsif e is null then st := 'Not met'; det := 'Nothing on record.';
      else det := e.title || ', ' || to_char(e.effective_on, 'FMMon FMDD, YYYY') || '.'; end if;
    elsif r.check_key = 'tcf_assessment' then
      if e is null then st := 'Not met'; det := 'No assessment on record.';
      elsif e.effective_on < today - 730 then st := 'Not met'; det := 'Last assessment ' || to_char(e.effective_on, 'FMMon YYYY') || ', more than two years ago. A TEA-funded assessment is available.';
      else det := 'Assessed ' || to_char(e.effective_on, 'FMMon YYYY') || '.'; due := e.effective_on + 730; end if;
    elsif r.check_key in ('coord_cyber','coord_ai') then
      t := case when r.check_key = 'coord_cyber' then 'Cybersecurity' else 'AI' end;
      if s.coordinator is null then st := 'Not met'; det := 'No coordinator on record, so no one is assigned this training.';
      else
        select max(completed_on) into due from cyber_training where group_kind = 'Coordinator' and course_kind = t and completed_on > tyend - 365 and completed_on <= tyend;
        if due is not null then det := coord_name || ' completed ' || lower(t) || ' training on ' || to_char(due, 'FMMon FMDD, YYYY') || ' for ' || to_char(tyend - 365, 'YYYY') || '–' || to_char(tyend, 'YY') || '.'; due := null;
        elsif not exists (select 1 from cyber_training where group_kind = 'Coordinator' and course_kind = t and completed_on > prev_tyend - 365 and completed_on <= prev_tyend)
              and not (t = 'AI' and prev_tyend < date '2026-08-31') then
          st := 'Not met'; due := tyend; det := 'Not completed for this year, and last year''s training (due ' || to_char(prev_tyend, 'FMMon FMDD, YYYY') || ') wasn''t either.';
        else
          due := tyend; days := tyend - today;
          st := case when days <= 45 then 'At risk' else 'Due' end;
          det := 'Not completed yet for ' || to_char(tyend - 365, 'YYYY') || '–' || to_char(tyend, 'YY') || '. Due by ' || to_char(tyend, 'FMMon FMDD, YYYY') || ' (' || days || ' days).';
        end if;
      end if;
    elsif r.check_key = 'trustee_cyber' then
      select count(distinct name), count(distinct name) filter (where completed_on > tyend - 365 and completed_on <= tyend),
             string_agg(distinct name, ', ') filter (where name not in (select name from cyber_training c2 where c2.org_id = o and c2.group_kind = 'Trustee' and c2.completed_on > tyend - 365 and c2.completed_on <= tyend))
        into n, m, names from cyber_training where group_kind = 'Trustee' and course_kind = 'Cybersecurity';
      if n = 0 then st := 'Not met'; det := 'No board members are on record.';
      elsif m = n then det := 'All ' || n || ' trustees completed training this year.';
      else
        due := tyend; days := tyend - today;
        st := case when days <= 45 then 'At risk' else 'Due' end;
        det := m || ' of ' || n || ' trustees done. Still to go: ' || names || '. Due by ' || to_char(tyend, 'FMMon FMDD, YYYY') || '.';
      end if;
    elsif r.check_key = 'staff_training' then
      select * into v from cyber_staff_training order by as_of desc limit 1;
      if v is null then st := 'Not met'; det := 'No staff completion numbers on record.';
      else
        x := round(v.completed * 100.0 / greatest(v.required, 1), 1);
        st := case when x >= s.staff_target_pct then 'Met' when x >= s.staff_target_pct - 10 then 'At risk' else 'Not met' end;
        det := to_char(v.completed, 'FM999,999') || ' of ' || to_char(v.required, 'FM999,999') || ' staff (' || x || '%) trained in the last ' || s.staff_frequency_months || ' months; the district''s target is ' || s.staff_target_pct || '%. As of ' || to_char(v.as_of, 'FMMon FMDD') || ', from ' || coalesce(v.source, 'the training system') || '.';
        if v.as_of < today - 120 and st = 'Met' then st := 'At risk'; det := det || ' These numbers are more than 4 months old.'; end if;
      end if;
    elsif r.check_key = 'training_cert' then
      if exists (select 1 from cyber_evidence where requirement = r.id and effective_on > prev_tyend - 365 and effective_on <= prev_tyend + 14) then
        det := 'Certified for ' || to_char(prev_tyend - 365, 'YYYY') || '–' || to_char(prev_tyend, 'YY') || '. Next certification due ' || to_char(tyend, 'FMMon FMDD, YYYY') || '.'; due := tyend;
        if exists (select 1 from cyber_evidence where requirement = r.id and effective_on > tyend - 365) then det := 'Certified for this year.'; due := null; end if;
      else st := 'Not met'; due := tyend; det := 'No certification on record for the year that ended ' || to_char(prev_tyend, 'FMMon FMDD, YYYY') || '.'; end if;
    elsif r.check_key in ('incident_48h','incident_final','tea_breach','parent_notice','ag_notice') then
      st := 'Met'; names := null; m := 0;
      for v in select * from cyber_incidents where detected_at > now() - interval '24 months' order by detected_at loop
        if r.check_key = 'incident_48h' then
          if v.txcc_reported_at is null then
            if now() < v.detected_at + interval '48 hours' then
              st := case when st = 'Not met' then st else 'At risk' end; due := (v.detected_at + interval '48 hours')::date;
              names := coalesce(names || ' ', '') || v.ref || ' is not reported yet; ' || round(extract(epoch from (v.detected_at + interval '48 hours' - now())) / 3600) || ' hours left.';
            else st := 'Not met'; names := coalesce(names || ' ', '') || v.ref || ' was never reported (discovered ' || to_char(v.detected_at, 'FMMon FMDD') || ').'; end if;
          elsif v.txcc_reported_at > v.detected_at + interval '48 hours' then
            st := case when st = 'Not met' then st else 'At risk' end;
            names := coalesce(names || ' ', '') || v.ref || ' was reported after ' || _cy_hours(v.detected_at, v.txcc_reported_at) || ' hours (limit 48).';
          else m := m + 1; end if;
        elsif r.check_key = 'incident_final' and v.recovered_at is not null then
          if v.txcc_final_at is null then
            if today <= _cy_add_bizdays(v.recovered_at, 10) then
              st := case when st = 'Not met' then st else 'At risk' end; due := _cy_add_bizdays(v.recovered_at, 10);
              names := coalesce(names || ' ', '') || v.ref || ' final report due ' || to_char(due, 'FMMon FMDD') || ' (' || (due - today) || ' days).';
            else st := 'Not met'; names := coalesce(names || ' ', '') || v.ref || ' final report was due ' || to_char(_cy_add_bizdays(v.recovered_at, 10), 'FMMon FMDD') || ' and hasn''t been filed.'; end if;
          elsif v.txcc_final_at::date > _cy_add_bizdays(v.recovered_at, 10) then
            st := case when st = 'Not met' then st else 'At risk' end; names := coalesce(names || ' ', '') || v.ref || ' final report was late.';
          else m := m + 1; end if;
        elsif r.check_key = 'tea_breach' and v.student_data then
          if v.tea_reported_at is null then
            if now() < v.detected_at + interval '48 hours' then st := case when st = 'Not met' then st else 'At risk' end; names := coalesce(names || ' ', '') || v.ref || ' needs a TEA report.';
            else st := 'Not met'; names := coalesce(names || ' ', '') || v.ref || ' involved student information and has no TEA report.'; end if;
          else m := m + 1; end if;
        elsif r.check_key = 'parent_notice' and v.student_data then
          if v.parents_notified_at is null then
            if now() < v.detected_at + interval '14 days' then st := case when st = 'Not met' then st else 'At risk' end; names := coalesce(names || ' ', '') || v.ref || ': parents not notified yet.';
            else st := 'Not met'; names := coalesce(names || ' ', '') || v.ref || ': parents were never notified.'; end if;
          else m := m + 1; end if;
        elsif r.check_key = 'ag_notice' and v.texans_affected >= 250 then
          if v.ag_notified_at is null and now() > v.detected_at + interval '30 days' then st := 'Not met'; names := coalesce(names || ' ', '') || v.ref || ': Attorney General notice is past 30 days.';
          elsif v.ag_notified_at is null then st := case when st = 'Not met' then st else 'At risk' end; due := (v.detected_at + interval '30 days')::date; names := coalesce(names || ' ', '') || v.ref || ': Attorney General notice due ' || to_char(due, 'FMMon FMDD') || '.';
          elsif v.individuals_notified_at is null and now() > v.detected_at + interval '60 days' then st := 'Not met'; names := coalesce(names || ' ', '') || v.ref || ': affected people not notified within 60 days.';
          else m := m + 1; end if;
        end if;
      end loop;
      det := coalesce(names, case when m > 0 then m || ' incident' || case when m > 1 then 's' else '' end || ' in the last 24 months handled on time.' else 'Nothing to report in the last 24 months.' end);
    elsif r.check_key in ('ir_plan') then
      if e is null then st := 'Not met'; det := 'No plan review on record.';
      elsif e.effective_on < today - 365 then st := 'Not met'; det := 'Last reviewed ' || to_char(e.effective_on, 'FMMon YYYY') || '.';
      else det := e.title || ', ' || to_char(e.effective_on, 'FMMon FMDD, YYYY') || '.'; due := e.effective_on + 365; end if;
    elsif r.check_key = 'covered_devices' then
      select count(*), coalesce(sum(device_count), 0), string_agg(app || ' on ' || device_count || ' device' || case when device_count > 1 then 's' else '' end, '; ') into n, m, names
        from cyber_prohibited where cleared_on is null;
      if n > 0 then st := 'Not met'; det := 'Found and not yet removed: ' || names || '.';
      else det := 'No open findings from device management.'; end if;
    elsif r.check_key in ('cipa_education','ferpa_notice') then
      if r.check_key = 'cipa_education' and not s.erate then st := 'N/A'; det := 'The district does not take E-Rate discounts for internet access or internal connections.';
      elsif exists (select 1 from cyber_evidence where requirement = r.id and effective_on >= _cy_sy_start(today)) then
        det := e.title || ', ' || to_char(e.effective_on, 'FMMon FMDD, YYYY') || '.';
      else
        due := case when r.check_key = 'ferpa_notice' then make_date(extract(year from _cy_sy_start(today))::int, 10, 1) else make_date(extract(year from _cy_sy_start(today))::int + 1, 3, 31) end;
        st := case when today > due then 'Not met' when due - today <= 45 then 'At risk' else 'Due' end;
        det := 'Nothing recorded for this school year yet. Target date ' || to_char(due, 'FMMon FMDD, YYYY') || '.';
      end if;
    elsif r.check_key = 'cipa_filter' then
      if not s.erate then st := 'N/A'; det := 'The district does not take E-Rate discounts for internet access or internal connections.';
      else
        select * into v from cyber_metrics where key = 'filter_coverage_pct';
        if v is null then st := 'Not met'; det := 'No filter coverage on record.';
        else st := case when v.value >= 100 then 'Met' when v.value >= 98 then 'At risk' else 'Not met' end; det := v.value || '% of district devices are filtered (as of ' || to_char(v.as_of, 'FMMon FMDD') || ').'; end if;
      end if;
    elsif r.check_key = 'dpa' then
      select count(*) filter (where dpa_signed_on is null), count(*) filter (where dpa_signed_on is not null and dpa_expires_on < today),
             count(*) filter (where dpa_signed_on is not null and dpa_expires_on between today and today + 60), count(*),
             string_agg(name || case when dpa_signed_on is null then ' (no agreement)' when dpa_expires_on < today then ' (expired ' || to_char(dpa_expires_on, 'FMMon FMDD') || ')' else ' (expires ' || to_char(dpa_expires_on, 'FMMon FMDD') || ')' end, ', ' order by name)
               filter (where dpa_signed_on is null or dpa_expires_on < today + 60)
        into n, m, days, x, names from cyber_apps where status = 'Approved' and student_data;
      if n + m > 0 then st := 'Not met'; det := (n + m) || ' of ' || x || ' apps that receive student data lack a current agreement: ' || names || '.';
      elsif days > 0 then st := 'At risk'; det := 'All ' || x || ' apps have agreements, but ' || names || ' expire soon.';
      else det := 'All ' || x || ' approved apps that receive student data have a current agreement.'; end if;
    elsif r.check_key = 'consent' then
      select count(*), string_agg(name, ', ' order by name) into n, names from cyber_apps where status = 'Approved' and used_by <> 'Staff' and consent_required and not consent_on_file;
      if n > 0 then st := 'Not met'; det := n || ' student app' || case when n > 1 then 's are' else ' is' end || ' in use without parent consent on file: ' || names || '.';
      else det := 'Every student app that needs consent has it on file.'; end if;
    elsif r.check_key in ('mfa','edr','local_admin') then
      select * into v from cyber_metrics where key = r.check_key || '_pct';
      if v is null then st := 'Not met'; det := 'No coverage numbers on record.';
      else
        st := case when v.value >= case when r.check_key = 'mfa' then 100 else 95 end then 'Met' when v.value >= case when r.check_key = 'mfa' then 95 else 85 end then 'At risk' else 'Not met' end;
        det := v.value || '% coverage as of ' || to_char(v.as_of, 'FMMon FMDD') || coalesce(' (' || v.source || ')', '') || '.';
      end if;
    elsif r.check_key = 'dmarc' then
      select * into v from cyber_metrics where key = 'dmarc_policy';
      if v is null then st := 'Not met'; det := 'No DMARC record on file.';
      else st := case when v.text_value in ('reject','quarantine') then 'Met' when v.text_value = 'none' then 'At risk' else 'Not met' end; det := 'DMARC policy is p=' || v.text_value || '.'; end if;
    elsif r.check_key = 'backups' then
      select * into v from cyber_metrics where key = 'restore_test_on';
      if v is null then st := 'Not met'; det := 'No restore test on record.';
      else
        days := today - v.as_of;
        st := case when days <= 90 then 'Met' when days <= 180 then 'At risk' else 'Not met' end;
        det := 'Last restore test ' || to_char(v.as_of, 'FMMon FMDD, YYYY') || ' (' || days || ' days ago). Offline copy: ' || coalesce((select text_value from cyber_metrics where key = 'offline_backup'), 'not recorded') || '.';
        due := v.as_of + 90;
      end if;
    elsif r.check_key = 'kev' then
      select * into v from cyber_metrics where key = 'kev_overdue';
      if v is null then st := 'Not met'; det := 'No vulnerability scan results on record.';
      else st := case when v.value = 0 then 'Met' when v.value <= 3 then 'At risk' else 'Not met' end; det := v.value || ' known exploited vulnerabilit' || case when v.value = 1 then 'y is' else 'ies are' end || ' past the patch date (scan of ' || to_char(v.as_of, 'FMMon FMDD') || ').'; end if;
    elsif r.check_key = 'unsupported_gear' then
      select count(*) filter (where q.due_fy < fy_of(today)), count(*) into n, m from _it_equipment_scored() q where q.category in ('Network','Wireless','Server','Firewall');
      if m = 0 then st := 'N/A'; det := 'No network gear in the equipment inventory.';
      else
        x := round(n * 100.0 / m, 1);
        st := case when n = 0 then 'Met' when x <= 5 then 'At risk' else 'Not met' end;
        det := to_char(n, 'FM999,999') || ' of ' || to_char(m, 'FM999,999') || ' network and server devices (' || x || '%) are past their expected life. See the replacement plan.';
      end if;
    end if;
    if r.required then
      if st <> 'N/A' then req_tot := req_tot + 1; req_met := req_met + case when st in ('Met','Due') then 1 when st = 'At risk' then 0.5 else 0 end; if st in ('Met','Due') then req_ok := req_ok + 1; end if; end if;
    else
      if st <> 'N/A' then best_tot := best_tot + 1; best_met := best_met + case when st in ('Met','Due') then 1 when st = 'At risk' then 0.5 else 0 end; if st in ('Met','Due') then best_ok := best_ok + 1; end if; end if;
    end if;
    items := items || jsonb_build_object('id', r.id, 'code', r.code, 'category', r.category, 'title', r.title, 'plain', r.plain, 'citation', r.citation, 'source', r.source,
      'required', r.required, 'frequency', r.frequency, 'owner', r.owner, 'fix', r.fix, 'hint', r.evidence_hint, 'check', r.check_key, 'applies', r.applies,
      'status', st, 'detail', det, 'due', due, 'evidence', ev);
  end loop;
  score := round((req_met * 3 + best_met) * 100.0 / greatest(req_tot * 3 + best_tot, 1), 1);
  if p_save then
    insert into cyber_audit_runs (run_by, score, required_met, required_total, best_met, best_total, results)
    values (current_person_id(), score, req_ok, req_tot, best_ok, best_tot, items) returning id into run_id;
  end if;
  return jsonb_build_object('id', run_id, 'run_at', now(), 'score', score, 'required_met', req_ok, 'required_total', req_tot, 'best_met', best_ok, 'best_total', best_tot, 'results', items);
end $$;

create or replace function cyber_run_audit() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare out jsonb;
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Running an audit needs "Manage cybersecurity compliance".', null); end if;
  out := _cy_audit(true);
  perform write_audit('technology.cyber.audit', 'Allowed', out ->> 'id');
  return out || jsonb_build_object('allowed', true);
end $$;
