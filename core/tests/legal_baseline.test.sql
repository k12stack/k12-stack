-- Core Legal & Governance Engine, phase 1: the central Texas baseline.
-- Spec: docs/knowledge-base/legal-governance/15-implementation-plan.md

-- ===== The baseline is loaded and complete =====
select t_ok(current_legal_baseline() = 'TX-2026.12.1' and (select status from legal_baselines where version = 'TX-2026.11.0') = 'superseded'
        and (select status from legal_baselines where version = 'TX-2026.12.0') = 'superseded'
        and (select count(*) = 1 from legal_baselines where jurisdiction = 'US-TX' and status = 'current'),
            'The Texas baseline TX-2026.12.1 (0190) is current; TX-2026.11.0 and TX-2026.12.0 are superseded');
select t_ok((select count(*) from legal_rules where baseline_version = 'TX-2026.11.0') = 40 and (select count(*) from legal_rules where baseline_version = 'TX-2026.12.0') = 86
        and (select count(*) from legal_rules where baseline_version = current_legal_baseline()) = 143,
            'The first baseline keeps its 40 rules, TX-2026.12.0 its 86; the current one has 143');
select t_ok(not exists (select 1 from legal_rules o where o.baseline_version in ('TX-2026.11.0', 'TX-2026.12.0')
                          and not exists (select 1 from legal_rules n where n.baseline_version = current_legal_baseline() and n.rule_id = o.rule_id)),
            'Every rule of the earlier baselines is carried into the current one: none was dropped');
select t_ok((select array_agg(n.rule_id order by n.rule_id) from legal_rules n join legal_rules o on o.rule_id = n.rule_id and o.baseline_version = 'TX-2026.11.0'
              where n.baseline_version = 'TX-2026.12.0' and (n.data - 'applicable_modules' - 'downstream_impacts') is distinct from (o.data - 'applicable_modules' - 'downstream_impacts'))
            = array['R-TX-PIA-004'], 'From TX-2026.11.0 to TX-2026.12.0, apart from the modules a rule applies to, one carried rule changed: R-TX-PIA-004, whose section was read in full');
select t_ok(not exists (select 1 from legal_rules n join legal_rules o on o.rule_id = n.rule_id and o.baseline_version = 'TX-2026.12.0'
              where n.baseline_version = 'TX-2026.12.1' and (n.data - 'applicable_modules' - 'downstream_impacts') is distinct from (o.data - 'applicable_modules' - 'downstream_impacts')),
            'From TX-2026.12.0 to TX-2026.12.1 no carried rule changed, apart from the modules it applies to (the Elevate module was added)');
select t_ok((select count(*) from legal_rules where baseline_version = current_legal_baseline() and data ? 'procedure' and rule_id !~ '^R-TX-APR') = 47
        and (select count(*) from legal_rules where baseline_version = current_legal_baseline() and rule_id ~ '^R-TX-PIA-1' and verification_status = 'UNVERIFIED' and cardinality(source_ids) = 0 and citation = 'Not read') = 4,
            'The 46 added rules and R-TX-PIA-004 are the procedures of Gov''t Code chapter 552; the four that were not read cite nothing');
select t_ok((select count(*) from legal_rules where baseline_version = current_legal_baseline() and rule_id ~ '^R-TX-APR-1' and data ? 'procedure' and verification_status = 'VERIFIED'
               and applicable_modules = array['elevate'] and cardinality(source_ids) between 1 and 2 and data #>> '{procedure,key}' like 'tx.apr.%') = 57,
            'The 57 educator appraisal rules (R-TX-APR-101 on) are verified, cite 19 TAC chapter 150 or Education Code chapter 21, and apply to the Elevate module');
select t_ok((select count(*) from legal_setting_defs where baseline_version = current_legal_baseline()) = 56 and (select count(*) from legal_setting_defs) = 168, '56 setting definitions are loaded for each version');
select t_ok((select count(*) from legal_setting_deps where baseline_version = current_legal_baseline()) = 56, 'Every setting has a dependency entry');
select t_ok((select count(*) from retention_series) = 464,
  '464 retention series rows (SD and GR) are loaded: 461 in the first baseline, and three withdrawn GR series added in 0115');
select t_ok((select count(*) from retention_schedules) = 2, 'Schedules SD and GR are recorded');
select t_ok((select count(*) from parent_permission_categories) = 14, '14 independent parent permission categories');
select t_ok((select count(*) from platform_safeguards) = 15, '15 platform safeguards');
select t_ok((select count(*) from legal_conflicts where baseline_version = current_legal_baseline()) = 3, '3 known conflicts');

-- ===== Integrity =====
select t_ok(not exists (select 1 from legal_rules r, unnest(r.source_ids) s where not exists (select 1 from legal_sources x where x.id = s)),
  'Every rule cites a source in the library');
select t_ok(not exists (select 1 from legal_rules r, unnest(r.source_ids) s join legal_sources x on x.id = s
                         where r.verification_status = 'VERIFIED' and x.status not in ('VERIFIED', 'REGULATORY GUIDANCE')),
  'No VERIFIED rule rests on an unverified source');
select t_ok(not exists (select 1 from legal_rules r, unnest(r.applicable_modules) m where not exists (select 1 from legal_modules x where x.id = m)),
  'Every module a rule names exists');
select t_ok(not exists (select 1 from legal_rules r, unnest(r.setting_keys) k
                         where not exists (select 1 from legal_setting_defs d where d.baseline_version = r.baseline_version and d.key = k)),
  'Every setting a rule names is defined');
select t_ok(not exists (select 1 from legal_conflicts c, unnest(c.rule_ids) id
                         where not exists (select 1 from legal_rules r where r.baseline_version = c.baseline_version and r.rule_id = id)),
  'Every conflict names real rules');
select t_ok((select record_series from legal_rules where rule_id = 'R-TX-REC-017' and baseline_version = current_legal_baseline()) @> array['SD3575-11', 'SD3350-03'],
  'Destroy-by series are marked (criminal history, law enforcement notifications)');
select t_ok((select resolution from legal_conflicts where conflict_id = 'CF-001' and baseline_version = current_legal_baseline()) = 'escalate',
  'The FERPA / Texas parent-definition conflict escalates to a person');

-- ===== Retention periods stay verbatim =====
select t_ok((select retention_period from retention_series where series_number = 'SD3200-01a') = 'PERMANENT.',
  'SD3200-01a academic records are PERMANENT, verbatim');
select t_ok((select retention_period from retention_series where series_number = 'GR1000-26c') = 'AV.',
  'AV is kept as AV, not turned into a number');
select t_ok((select count(*) from retention_series where verification_status = 'REQUIRES REVIEW') = 16,
  '16 rows are flagged REQUIRES REVIEW: the ones whose retention cell covers several sub-items');
-- 0115: the series were compared row by row with TSLAC's Word editions and every abridged cell was completed.
select t_ok((select count(*) from retention_series where description_abridged or coalesce(description, '') like '%…%'
               or coalesce(retention_period, '') like '%…%' or coalesce(remarks, '') like '%…%' or title like '%…%') = 0,
  'No series text is abridged any more');
select t_ok((select retention_period from retention_series where series_number = 'GR1025-28') = 'FE + 5 years.'
        and (select description from retention_series where series_number = 'GR1025-28') like 'Bank statements%reconciliations%',
  'Banking records (GR1025-28) carry their full description, which names bank statements and reconciliations');
select t_ok((select record_type from retention_series where series_number = 'GR5825-17') = 'withdrawn',
  'A withdrawn series is recorded as withdrawn, so it cannot be chosen to classify a record');
select t_ok((select data ->> 'verification_note' from retention_series where series_number = 'GR1000-43') like '%Editions differ%',
  'Where TSLAC''s web and Word editions differ, the row says so');

-- ===== Read functions =====
select t_ok(legal_rule('R-US-FERPA-002') ->> 'citation' = '34 CFR §99.4', 'legal_rule returns FERPA §99.4');
select t_ok(jsonb_array_length(legal_rule('R-US-FERPA-002') -> 'sources') = 1, 'legal_rule includes its sources');
select t_ok(legal_rule('R-NOPE-XXX-999') is null, 'An unknown rule returns nothing');
select t_ok((select count(*) from legal_rules_for('parent_portal')) >= 10, 'legal_rules_for finds the parent portal rules');
select t_ok((select count(*) from legal_rules_for(null, 'SD3250-02')) = 1, 'legal_rules_for finds the IDEA rule by series');
select t_ok(legal_setting_def('records.av_interpretations') ->> 'category' = 'district_policy_decision', 'legal_setting_def returns the category');
select t_ok(jsonb_array_length(legal_setting_def('holds.triggers') -> 'rules') >= 3, 'legal_setting_def lists the governing rules');
select t_ok((select r ->> 'retention_period' from retention_series_lookup('SD3300-04') r) like 'Date of withdrawal + 7 years%',
  'retention_series_lookup returns the verbatim period');

-- ===== Read-only to everyone but migrations =====
set role authenticated;
select t_ok((select count(*) from legal_rules where baseline_version = current_legal_baseline()) = 143, 'Signed-in staff can read the baseline');
do $$ begin
  begin
    update legal_rules set citation = 'changed';
    raise exception 'FAIL - staff could change a baseline rule';
  exception when insufficient_privilege then raise notice 'ok - Staff can''t change baseline rules';
  end;
  begin
    insert into retention_series (schedule_code, edition, series_number, title, record_type, verification_status, data)
    values ('SD', 'x', 'x', 'x', 'series', 'VERIFIED', '{}');
    raise exception 'FAIL - staff could add a retention series';
  exception when insufficient_privilege then raise notice 'ok - Staff can''t add retention series';
  end;
end $$;
reset role;

set role k12_app;
do $$ begin
  begin
    delete from legal_sources;
    raise exception 'FAIL - server functions could delete sources';
  exception when insufficient_privilege then raise notice 'ok - Server functions can''t delete sources';
  end;
end $$;
reset role;

set role anon;
do $$ begin
  begin
    perform legal_rule('R-US-FERPA-002');
    raise exception 'FAIL - signed-out visitors could call legal_rule';
  exception when insufficient_privilege then raise notice 'ok - Signed-out visitors can''t call the baseline functions';
  end;
end $$;
reset role;
