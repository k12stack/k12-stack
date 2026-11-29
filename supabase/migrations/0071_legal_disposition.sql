-- Core Legal & Governance Engine, phase 4: records disposition.
-- Spec: docs/knowledge-base/legal-governance/05-destruction-and-disposition.md, 04-av-retention.md,
--       08-electronic-records.md, 15-implementation-plan.md (phase 4).
--
-- Nothing here destroys a record on its own. The flow is:
--   eligible_for_disposition -> lists records that look eligible (staff or AI may run it; read-only)
--   request_destruction      -> a person asks; the six gates run on every record; ineligible ones are refused
--   approve_destruction      -> the roles the district requires sign; no self-approval; never the System Architect
--   execute_destruction      -> gates run AGAIN (a hold placed after approval wins); the method must fit the
--                               record's confidentiality; every copy is planned; the PERMANENT log is written
-- Retention text is never turned into a date unless it is VERIFIED and simple (CLAUDE.md, records KB rule 6).

-- ---------------------------------------------------------------- retention computation
create or replace function _retention_state(p_series text, p_triggers jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  s retention_series;
  txt text; m text[]; n numeric; unit text; trig text; tdate date; ext numeric; av jsonb; due date;
  trigger_map jsonb := '{"":"created","FE":"fiscal_year_end","CE":"calendar_year_end","US":"superseded",
                         "Date of withdrawal":"withdrawal","Date of separation":"separation",
                         "Cessation of services":"services_ended","End of program year":"program_year_end"}';
  destroy_by text[];
begin
  select * into s from retention_series where series_number = p_series and record_type = 'series' order by edition desc limit 1;
  if not found then return jsonb_build_object('state', 'needs_human_rule', 'reason', format('%s isn''t a series in the baseline.', p_series)); end if;
  if s.verification_status <> 'VERIFIED' then
    return jsonb_build_object('state', 'needs_human_rule', 'reason', format('%s is %s; a person must set its rule.', p_series, s.verification_status));
  end if;
  txt := trim(coalesce(s.retention_period, ''));
  if txt like 'PERMANENT%' then return jsonb_build_object('state', 'permanent', 'reason', format('%s is PERMANENT.', p_series)); end if;
  if txt like 'AV%' then
    av := legal_value('records.av_interpretations') -> p_series;
    if av is null then
      return jsonb_build_object('state', 'av_unconfigured', 'reason', format('%s is AV with no approved district interpretation: UNCONFIGURED (13 TAC §7.131).', p_series));
    end if;
    if av ->> 'interpretation' = 'permanent' then return jsonb_build_object('state', 'permanent', 'reason', 'The district keeps this AV series permanently.'); end if;
    if av ->> 'interpretation' <> 'fixed_period' or jsonb_typeof(av -> 'period_years') <> 'number' then
      return jsonb_build_object('state', 'needs_human_rule', 'reason', format('AV interpretation "%s" needs a person to decide each disposition.', av ->> 'interpretation'));
    end if;
    n := (av ->> 'period_years')::numeric; unit := 'years'; trig := 'created';
  else
    select record_series into destroy_by from legal_rules where baseline_version = current_legal_baseline() and rule_id = 'R-TX-REC-017';
    if p_series = any (destroy_by) then
      return jsonb_build_object('state', 'destroy_by', 'reason', format('%s must be destroyed by a deadline (R-TX-REC-017); a person confirms the date.', p_series));
    end if;
    m := regexp_match(txt, '^(?:(FE|CE|US|Date of withdrawal|Date of separation|Cessation of services|End of program year)\s*\+\s*)?(\d+)\s*(years?|months?|days?)\.?$');
    if m is null then
      return jsonb_build_object('state', 'needs_human_rule', 'reason', format('"%s" isn''t a simple period; a person must set the rule. No date is computed.', txt));
    end if;
    n := m[2]::numeric; unit := m[3]; trig := trigger_map ->> coalesce(m[1], '');
  end if;
  ext := coalesce((legal_value('records.local_extensions') -> p_series ->> 'extra_years')::numeric, 0);
  tdate := nullif(p_triggers ->> trig, '')::date;
  if tdate is null then
    return jsonb_build_object('state', 'trigger_unknown', 'trigger', trig, 'period', txt,
                              'reason', format('%s: the %s date isn''t recorded, so no date is computed.', p_series, replace(trig, '_', ' ')));
  end if;
  due := case when unit like 'year%' then tdate + make_interval(years => (n + ext)::int)
              when unit like 'month%' then tdate + make_interval(months => n::int) + make_interval(years => ext::int)
              else tdate + make_interval(days => n::int) + make_interval(years => ext::int) end;
  return jsonb_build_object('state', case when due <= current_date then 'expired' else 'running' end,
                            'trigger', trig, 'trigger_date', tdate, 'period', txt, 'extension_years', ext, 'eligible_on', due,
                            'reason', case when due <= current_date then null
                                           else format('%s: retention runs until %s (%s%s).', p_series, due, txt,
                                                       case when ext > 0 then format(' + %s years local extension', ext) else '' end) end);
end $$;

-- ---------------------------------------------------------------- the six gates (minus approvals, which belong to the request)
create or replace function disposition_gates(p_table text, p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  c record; st jsonb; reasons text[] := '{}'; series text[] := '{}';
  classified boolean; adopted boolean := true; rule_ok boolean := true; expired boolean := true; held uuid[]; other text[] := '{}';
  meta jsonb; destroy_by boolean := false;
begin
  if (select current_level()) not between 1 and 5 then return jsonb_build_object('eligible', false, 'reasons', jsonb_build_array('Staff only.')); end if;
  classified := exists (select 1 from record_classifications where table_name = p_table and record_id = p_id);
  if not classified then reasons := array_append(reasons, 'The record isn''t classified to a retention series (LGC §202.001).'); end if;
  for c in select * from record_classifications where table_name = p_table and record_id = p_id order by series_number loop
    series := array_append(series, c.series_number);
    if coalesce(legal_value('records.schedule_' || lower(left(c.series_number, 2)) || '.adopted') #>> '{}', '') <> 'yes' then
      adopted := false;
      reasons := array_append(reasons, format('Schedule %s isn''t recorded as adopted; its periods can''t be used for destruction.', left(c.series_number, 2)));
    end if;
    st := _retention_state(c.series_number, c.trigger_dates);
    if st ->> 'state' in ('needs_human_rule', 'permanent', 'av_unconfigured', 'trigger_unknown') then
      rule_ok := false; reasons := array_append(reasons, st ->> 'reason');
    elsif st ->> 'state' = 'running' then
      expired := false; reasons := array_append(reasons, st ->> 'reason');
    elsif st ->> 'state' = 'destroy_by' then
      destroy_by := true;
    end if;
    if c.series_number = 'SD3250-02' and nullif(c.trigger_dates ->> 'parent_notice_sent', '') is null then
      other := array_append(other, 'Special education records: parents must be informed before destruction (34 CFR §300.624; SD3250-02).');
    end if;
  end loop;
  if _record_key_column(p_table) is not null then
    execute format('select to_jsonb(t) from %I t where t.%I::text = $1', p_table, _record_key_column(p_table)) into meta using p_id;
  end if;
  if meta is null then other := array_append(other, 'The record no longer exists.'); end if;
  held := _holds_on(p_table, p_id, coalesce(meta, '{}'));
  if cardinality(held) > 0 then
    reasons := array_append(reasons, format('Under legal hold %s (LGC §202.002).',
                 (select string_agg('H-' || hold_no, ', ' order by hold_no) from legal_holds where id = any (held))));
  end if;
  reasons := reasons || other;
  return jsonb_build_object(
    'table', p_table, 'id', p_id, 'series', to_jsonb(series),
    'gates', jsonb_build_object('classified', classified, 'schedule_adopted', classified and adopted,
                                'rule_exists', classified and rule_ok, 'expired', classified and rule_ok and expired,
                                'no_hold', cardinality(held) = 0, 'no_other_restriction', cardinality(other) = 0),
    'destroy_by', destroy_by,
    'eligible', classified and adopted and rule_ok and expired and cardinality(held) = 0 and cardinality(other) = 0,
    'reasons', to_jsonb(reasons));
end $$;

-- Lists records that look eligible. Builds a list only; destroys nothing (AI may call it through staff).
create or replace function eligible_for_disposition(p_series text default null, p_limit int default 200) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(g), '[]') from (
    select disposition_gates(c.table_name, c.record_id) g
      from (select distinct table_name, record_id from record_classifications
             where p_series is null or series_number = p_series) c
     limit greatest(1, least(p_limit, 1000))) x
   where (g ->> 'eligible')::boolean and (select current_level()) between 1 and 5
$$;

-- ---------------------------------------------------------------- requests, approvals, execution, log
create table disposition_requests (
  id              uuid primary key default gen_random_uuid(),
  request_no      int not null,
  category        text not null,                 -- a key of disposition.approval_matrix
  confidentiality text not null check (confidentiality in ('public', 'confidential')),
  reason          text not null,
  status          text not null default 'pending_approval' check (status in ('pending_approval', 'approved', 'executed', 'cancelled')),
  required_roles  text[] not null,
  requested_by    uuid not null references people(id),
  requested_at    timestamptz not null default now(),
  approved_at     timestamptz,
  method          text,
  certificate_id  text,
  executed_by     uuid references people(id),
  executed_at     timestamptz
);
select _org_table('disposition_requests');
create unique index disposition_requests_number on disposition_requests (org_id, request_no);

create table disposition_items (
  id         uuid primary key default gen_random_uuid(),
  request_id uuid not null references disposition_requests(id) on delete cascade,
  table_name text not null,
  record_id  text not null,
  gates      jsonb not null                     -- gate results when requested
);
select _org_table('disposition_items');
create unique index disposition_items_one on disposition_items (request_id, table_name, record_id);

create table disposition_approvals (
  id         uuid primary key default gen_random_uuid(),
  request_id uuid not null references disposition_requests(id) on delete cascade,
  approver   uuid not null references people(id),
  role       text not null,
  note       text,
  at         timestamptz not null default now()
);
select _org_table('disposition_approvals');
create unique index disposition_approvals_once on disposition_approvals (request_id, approver);

-- Records documenting disposition are PERMANENT (Schedule GR, GR1000-40b). The log records WHAT was
-- destroyed, under which rule, by whom and how; never the content.
create table disposition_log (
  id             uuid primary key default gen_random_uuid(),
  request_id     uuid not null references disposition_requests(id),
  table_name     text not null,
  record_id      text not null,
  series         jsonb not null,
  retention      jsonb not null,                -- the computed state per series at execution
  method         text not null,
  copies         jsonb not null,                -- every copy from record_lineage and how each is handled
  approvals      jsonb not null,
  certificate_id text,
  executed_by    uuid not null references people(id),
  executed_at    timestamptz not null default now()
);
select _org_table('disposition_log');

create or replace function _disposition_log_permanent() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- Deleting a whole organization (its row already gone) is the only way these rows leave.
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'Disposition records are permanent (Schedule GR, GR1000-40b) and can''t be changed or deleted.' using errcode = 'P0001';
end $$;
create trigger disposition_log_permanent before update or delete on disposition_log for each row execute function _disposition_log_permanent();
create trigger disposition_requests_keep before delete on disposition_requests for each row execute function _disposition_log_permanent();

create policy disposition_requests_read on disposition_requests for select to authenticated using ((select current_level()) between 1 and 5);
create policy disposition_items_read on disposition_items for select to authenticated using ((select current_level()) between 1 and 5);
create policy disposition_approvals_read on disposition_approvals for select to authenticated using ((select current_level()) between 1 and 5);
create policy disposition_log_read on disposition_log for select to authenticated using ((select current_level()) between 1 and 5);
grant select on disposition_requests, disposition_items, disposition_approvals, disposition_log to authenticated;

-- Roles a request needs, from the district's settings (05-destruction-and-disposition.md).
create or replace function _disposition_roles(p_category text) returns text[]
language sql stable security definer set search_path = public as $$
  select array_remove(array[
    case when (legal_value('disposition.require_rmo'))::boolean then 'records_management_officer' end,
    case when (legal_value('disposition.require_department_head'))::boolean then 'department_head' end,
    case when (legal_value('disposition.require_superintendent'))::boolean then 'superintendent' end,
    case when legal_value('disposition.require_legal_categories') ? p_category then 'legal_counsel' end], null)
$$;

create or replace function _holds_disposition_role(p_person uuid, p_role text) returns boolean
language sql stable security definer set search_path = public as $$
  select case p_role
    when 'department_head' then person_rank(p_person) >= 5 or chief_over(p_person)
    when 'superintendent' then exists (select 1 from people where id = p_person and level = 5)
    else _holds_legal_role(p_person, p_role) end
$$;

create or replace function request_destruction(p_items jsonb, p_category text, p_reason text, p_confidentiality text default 'confidential')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); it jsonb; g jsonb; refused jsonb := '[]'; ok jsonb := '[]'; rid uuid; n int;
begin
  if (select current_level()) not between 2 and 5 then
    return refuse('records.disposition.request', 'Only district staff (not the System Architect or trustees) request destruction.', p_category);
  end if;
  if not (legal_value('disposition.approval_matrix') ? p_category) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a record category from the district''s approval matrix.');
  end if;
  if p_category = 'under_hold' then
    return jsonb_build_object('allowed', false, 'reason', 'Records under a hold have no routine disposition. Release the hold first.');
  end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why these records are being destroyed.'); end if;
  if p_confidentiality not in ('public', 'confidential') then return jsonb_build_object('allowed', false, 'reason', 'Confidentiality is public or confidential.'); end if;
  for it in select * from jsonb_array_elements(coalesce(p_items, '[]')) loop
    g := disposition_gates(it ->> 'table', it ->> 'id');
    if (g ->> 'eligible')::boolean then ok := ok || g; else refused := refused || g; end if;
  end loop;
  if jsonb_array_length(ok) = 0 then
    perform write_audit('records.disposition.request', 'Denied', format('%s: no eligible records', p_category));
    return jsonb_build_object('allowed', false, 'reason', 'None of these records is eligible for destruction.', 'refused', refused);
  end if;
  select coalesce(max(request_no), 0) + 1 into n from disposition_requests;
  insert into disposition_requests (request_no, category, confidentiality, reason, required_roles, requested_by)
  values (n, p_category, p_confidentiality, p_reason, _disposition_roles(p_category), me) returning id into rid;
  insert into disposition_items (request_id, table_name, record_id, gates)
  select rid, x ->> 'table', x ->> 'id', x from jsonb_array_elements(ok) x;
  perform write_audit('records.disposition.request', 'Allowed', format('DR-%s %s: %s records', n, p_category, jsonb_array_length(ok)));
  return jsonb_build_object('allowed', true, 'id', rid, 'request_no', n, 'records', jsonb_array_length(ok),
                            'refused', refused, 'approvals_needed', to_jsonb(_disposition_roles(p_category)),
                            'dual_approval', legal_value('disposition.dual_approval'));
end $$;

create or replace function approve_destruction(p_request uuid, p_role text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r disposition_requests; missing text[]; people_count int;
begin
  select * into r from disposition_requests where id = p_request for update;
  if not found or r.status <> 'pending_approval' then return jsonb_build_object('allowed', false, 'reason', 'Only a pending request can be approved.'); end if;
  if r.requested_by = me then return refuse('records.disposition.approve', 'No one approves their own request.', 'DR-' || r.request_no); end if;
  if exists (select 1 from people where id = me and level = 6) then
    return refuse('records.disposition.approve', 'The System Architect never approves.', 'DR-' || r.request_no);
  end if;
  if not p_role = any (r.required_roles) then
    return jsonb_build_object('allowed', false, 'reason', format('This request doesn''t need a %s approval.', replace(p_role, '_', ' ')));
  end if;
  if not _holds_disposition_role(me, p_role) then
    return refuse('records.disposition.approve', format('You don''t hold the %s role.', replace(p_role, '_', ' ')), 'DR-' || r.request_no);
  end if;
  if exists (select 1 from disposition_approvals where request_id = p_request and approver = me) then
    return jsonb_build_object('allowed', false, 'reason', 'You''ve already signed. Each role needs a different person.');
  end if;
  insert into disposition_approvals (request_id, approver, role, note) values (p_request, me, p_role, p_note);
  select array(select x from unnest(r.required_roles) x where not exists (select 1 from disposition_approvals a where a.request_id = p_request and a.role = x))
    into missing;
  select count(distinct approver) into people_count from disposition_approvals where request_id = p_request;
  if (legal_value('disposition.dual_approval'))::boolean and people_count < 2 and cardinality(missing) = 0 then
    missing := array['a second approver'];
  end if;
  if cardinality(missing) = 0 then
    update disposition_requests set status = 'approved', approved_at = now() where id = p_request;
    perform _publish('governance.disposition.approved', jsonb_build_object('request_no', r.request_no, 'id', r.id), null);
  end if;
  perform write_audit('records.disposition.approve', 'Allowed', format('DR-%s as %s', r.request_no, p_role));
  return jsonb_build_object('allowed', true, 'status', case when cardinality(missing) = 0 then 'approved' else 'pending_approval' end,
                            'still_needed', to_jsonb(missing));
end $$;

-- Executes an approved request. Every gate runs again; a record that fails now (for example a hold placed
-- after approval) is skipped, never destroyed.
create or replace function execute_destruction(p_request uuid, p_method text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := current_person_id(); r disposition_requests; it disposition_items; g jsonb;
  allowed_methods jsonb; done int := 0; skipped jsonb := '[]'; copies jsonb; approvals jsonb; cert text; retention jsonb;
begin
  select * into r from disposition_requests where id = p_request for update;
  if not found or r.status <> 'approved' then return jsonb_build_object('allowed', false, 'reason', 'Only an approved request can be carried out.'); end if;
  if (select current_level()) not between 2 and 5 then
    return refuse('records.disposition.execute', 'Only district staff carry out destruction.', 'DR-' || r.request_no);
  end if;
  allowed_methods := legal_value('edisposal.methods_by_class') -> r.confidentiality;
  if p_method in ('delete', 'recycle_bin', 'revoke_access') or not coalesce(allowed_methods ? p_method, false) then
    return jsonb_build_object('allowed', false, 'reason',
      format('"%s" isn''t an approved method for %s records. Allowed: %s. A plain delete, recycle bin or loss of access is never secure destruction.',
             p_method, r.confidentiality, (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(allowed_methods, '[]')) x)));
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('by', approver, 'role', role, 'at', at) order by at), '[]') into approvals
    from disposition_approvals where request_id = p_request;
  cert := case when (legal_value('disposition.certificate_required'))::boolean then 'DC-' || r.request_no end;
  for it in select * from disposition_items where request_id = p_request loop
    g := disposition_gates(it.table_name, it.record_id);
    if not (g ->> 'eligible')::boolean then
      skipped := skipped || jsonb_build_object('table', it.table_name, 'id', it.record_id, 'reasons', g -> 'reasons');
      continue;
    end if;
    select coalesce(jsonb_agg(jsonb_build_object('system', l.system, 'kind', l.kind, 'copy_ref', l.copy_ref,
             'action', case when l.kind = 'backup' then format('ages out within %s days', legal_value('edisposal.backup_expiry_days')) else p_method end)), '[]')
      into copies from record_lineage l where l.table_name = it.table_name and l.record_id = it.record_id;
    select coalesce(jsonb_object_agg(c.series_number, _retention_state(c.series_number, c.trigger_dates)), '{}') into retention
      from record_classifications c where c.table_name = it.table_name and c.record_id = it.record_id;
    insert into disposition_log (request_id, table_name, record_id, series, retention, method, copies, approvals, certificate_id, executed_by)
    values (p_request, it.table_name, it.record_id, g -> 'series', retention, p_method,
            jsonb_build_array(jsonb_build_object('system', 'k12stack', 'kind', 'primary', 'action', p_method)) || copies,
            approvals, cert, me);
    begin
      execute format('delete from %I where %I::text = $1', it.table_name, _record_key_column(it.table_name)) using it.record_id;
    exception when raise_exception then
      if sqlerrm like '%legal hold%' then
        raise exception 'A legal hold appeared during destruction; nothing in this request was destroyed.' using errcode = 'P0001';
      end if;
      raise;
    end;
    delete from record_classifications where table_name = it.table_name and record_id = it.record_id;
    delete from record_lineage where table_name = it.table_name and record_id = it.record_id;
    done := done + 1;
  end loop;
  update disposition_requests set status = 'executed', method = p_method, certificate_id = cert, executed_by = me, executed_at = now()
   where id = p_request;
  perform write_audit('records.disposition.execute', 'Allowed', format('DR-%s: %s destroyed by %s, %s skipped', r.request_no, done, p_method, jsonb_array_length(skipped)));
  perform _publish('governance.disposition.executed', jsonb_build_object('request_no', r.request_no, 'destroyed', done), null);
  return jsonb_build_object('allowed', true, 'destroyed', done, 'skipped', skipped, 'certificate_id', cert,
                            'complete_when', format('all copies processed; backups age out within %s days', legal_value('edisposal.backup_expiry_days')));
end $$;

-- AI suggestions are never approvals: there is no path from an AI draft to these functions, and every
-- approval and execution is tied to a signed-in person (docs/security.md; safeguard SG-03).

revoke all on function _retention_state(text, jsonb), disposition_gates(text, text), eligible_for_disposition(text, int),
  _disposition_log_permanent(), _disposition_roles(text), _holds_disposition_role(uuid, text),
  request_destruction(jsonb, text, text, text), approve_destruction(uuid, text, text), execute_destruction(uuid, text) from public, anon;
grant execute on function disposition_gates(text, text), eligible_for_disposition(text, int),
  request_destruction(jsonb, text, text, text), approve_destruction(uuid, text, text), execute_destruction(uuid, text) to authenticated;

select _hand_functions_to_app();
