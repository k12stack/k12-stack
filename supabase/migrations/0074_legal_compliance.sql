-- Core Legal & Governance Engine, phase 7: the compliance dashboard, the legal review queue, and one baseline per
-- district's jurisdiction, so a district in another state runs on its own law side by side with Texas districts.
-- Spec: docs/knowledge-base/legal-governance/15-implementation-plan.md (phase 7), 14-legal-review-and-verification.md.
-- Status words never say "compliant": a number with nothing open says "Nothing open", never that the law is met.

-- ===========================================================================
-- 1. Each district's jurisdiction picks its baseline
-- ===========================================================================
create table district_jurisdictions (
  jurisdiction text not null,                     -- e.g. US-TX; must have a current baseline
  reference    text not null,                     -- board action or charter
  set_by       uuid references people(id),
  set_at       timestamptz not null default now()
);
select _org_table('district_jurisdictions');
create unique index district_jurisdictions_one on district_jurisdictions (org_id);
create policy district_jurisdictions_read on district_jurisdictions for select to authenticated using (true);
revoke insert, update, delete, truncate on district_jurisdictions from authenticated, anon;
grant select on district_jurisdictions to authenticated;

-- Every district on K12 Stack today is in Texas; a district with no row is US-TX.
create or replace function district_jurisdiction() returns text
language sql stable set search_path = public as $$
  select coalesce((select jurisdiction from district_jurisdictions limit 1), 'US-TX')
$$;

-- Same function as 0067; with no argument it now follows the district's jurisdiction.
create or replace function current_legal_baseline(p_jurisdiction text default null) returns text
language sql stable set search_path = public as $$
  select version from legal_baselines where jurisdiction = coalesce(p_jurisdiction, district_jurisdiction()) and status = 'current'
$$;

-- Retention schedules belong to a jurisdiction. A district reads only its own jurisdiction's schedules and series,
-- so a Texas series number can never be applied in another state (and the reverse).
alter table retention_schedules add column if not exists jurisdiction text not null default 'US-TX';
drop policy if exists retention_schedules_read on retention_schedules;
create policy retention_schedules_read on retention_schedules for select to authenticated using (jurisdiction = district_jurisdiction());
drop policy if exists retention_series_read on retention_series;
create policy retention_series_read on retention_series for select to authenticated using (
  exists (select 1 from retention_schedules sc where sc.code = retention_series.schedule_code and sc.edition = retention_series.edition));

-- Moving a district to another jurisdiction is the Superintendent's call, with a board reference, and only before
-- any record has been classified under the old one (moving classified records needs a migration plan and counsel).
create or replace function set_district_jurisdiction(p_jurisdiction text, p_reference text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if (select current_level()) is distinct from 5 then
    return refuse('core.legal_baseline.set', 'The Superintendent sets the district''s jurisdiction, with a board reference.', p_jurisdiction);
  end if;
  if coalesce(trim(p_reference), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Cite the board action.'); end if;
  if not exists (select 1 from legal_baselines where jurisdiction = p_jurisdiction and status = 'current') then
    return jsonb_build_object('allowed', false, 'reason', format('There is no current legal baseline for %s.', p_jurisdiction));
  end if;
  if p_jurisdiction <> district_jurisdiction() and (exists (select 1 from record_classifications)
       or exists (select 1 from legal_config_versions where status in ('pending_approval', 'approved'))) then
    return refuse('core.legal_baseline.set', 'Records or legal settings already use this district''s current baseline. Moving them needs a migration plan reviewed by counsel.', p_jurisdiction);
  end if;
  insert into district_jurisdictions (jurisdiction, reference, set_by) values (p_jurisdiction, p_reference, me)
  on conflict (org_id) do update set jurisdiction = excluded.jurisdiction, reference = excluded.reference, set_by = me, set_at = now();
  perform write_audit('core.legal_baseline.set', 'Allowed', format('%s (%s)', p_jurisdiction, p_reference));
  perform _publish('core.legal_baseline.changed', jsonb_build_object('jurisdiction', p_jurisdiction, 'baseline', current_legal_baseline()), null);
  return jsonb_build_object('allowed', true, 'baseline', current_legal_baseline());
end $$;

-- ===========================================================================
-- 2. The legal review queue (spec 14), on the one task engine
-- ===========================================================================
alter table tasks drop constraint if exists tasks_kind_check;
alter table tasks add constraint tasks_kind_check check (kind in ('public_information', 'board_question', 'trustee_request', 'legal_review', 'other'));

-- The district's answers to the open questions. The questions themselves come from the baseline (rules that are
-- LEGAL REVIEW REQUIRED or UNVERIFIED, conflicts that escalate, settings that need counsel) and from cases
-- (court orders awaiting review, 18th-birthday reviews). Answering records counsel's guidance; it never turns an
-- unverified rule into enforced law and never changes a setting (settings change only through propose_legal_change).
create table legal_review_items (
  id          uuid primary key default gen_random_uuid(),
  item_key    text not null,                       -- rule:R-.. | conflict:CF-.. | setting:key
  task        uuid references tasks(id),
  status      text not null default 'open' check (status in ('open', 'answered')),
  answer      text,
  reference   text,                                -- counsel memo, opinion letter, board item
  answered_by uuid references people(id),
  answered_at timestamptz,
  opened_at   timestamptz not null default now()
);
select _org_table('legal_review_items');
create unique index legal_review_items_one on legal_review_items (org_id, item_key);
select _legal_hold_guard_on('legal_review_items');

-- People who oversee legal compliance: the Superintendent, chiefs, and holders of a legal role.
-- Not the System Architect (structure only) and not trustees (they don't read district records).
create or replace function _legal_overseer(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and active and level in (4, 5))
      or exists (select 1 from legal_role_holders where person_id = p_person and ended_at is null)
$$;

create policy legal_review_items_read on legal_review_items for select to authenticated using (_legal_overseer(current_person_id()));
revoke insert, update, delete, truncate on legal_review_items from authenticated, anon;
grant select on legal_review_items to authenticated;

-- Every item on the queue, open or answered, with how long it has been open
create or replace function _legal_review_queue() returns table (item_key text, kind text, title text, citation text, status text,
  opened_at timestamptz, age_days int, task uuid, answered_at timestamptz)
language sql stable security definer set search_path = public as $$
  with base as (
    select 'rule:' || r.rule_id as item_key, 'rule' as kind, r.rule_name as title, r.citation, r.verification_status as why
      from legal_rules r where r.baseline_version = current_legal_baseline()
       and r.verification_status in ('LEGAL REVIEW REQUIRED', 'UNVERIFIED') and r.superseded_date is null
    union all
    select 'conflict:' || c.conflict_id, 'conflict', coalesce(c.data ->> 'description', c.data ->> 'consequence', c.conflict_id),
           array_to_string(array(select jsonb_array_elements_text(c.data -> 'rules')), ', '), 'escalate'
      from legal_conflicts c where c.baseline_version = current_legal_baseline() and c.data ->> 'resolution' = 'escalate'
    union all
    select 'setting:' || d.key, 'setting', d.data ->> 'name', array_to_string(array(select jsonb_array_elements_text(d.data -> 'governing_rules')), ', '),
           'legal review required'
      from legal_setting_defs d where d.baseline_version = current_legal_baseline() and d.data ->> 'legal_review' = 'required'
  ),
  dated as (
    select b.*, i.task, i.answered_at,
           case when b.kind = 'setting' then
                  case when exists (select 1 from legal_config_versions v where v.setting_key = substr(b.item_key, 9) and v.status = 'approved')
                       then 'answered' else 'open' end
                else coalesce(i.status, 'open') end as status,
           coalesce(i.opened_at, (select min(created_at) from people)) as opened_at
      from base b left join legal_review_items i on i.item_key = b.item_key
  )
  select item_key, kind, title, citation, status, opened_at,
         (current_date - opened_at::date)::int, task, answered_at from dated
  union all
  select 'court_order:' || o.id, 'court_order', format('Court order %s (%s)', o.order_no, o.court), 'Fam. Code ch. 153; 34 CFR §99.4',
         case when o.review_status in ('reviewed', 'superseded') then 'answered' else 'open' end, o.uploaded_at,
         (current_date - o.uploaded_at::date)::int, null::uuid, o.reviewed_at
    from court_orders o
  union all
  select 'age18:' || r.id, 'age18', 'Rights review: a student turned 18', '34 CFR §99.3; Educ. Code §26.002; parents.age18_transfer',
         r.status::text, r.opened_at, (current_date - r.opened_at::date)::int, null::uuid, r.resolved_at
    from student_rights_reviews r
$$;

create or replace function legal_review_queue(p_status text default 'open') returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _legal_overseer(current_person_id()) then
    return jsonb_build_object('allowed', false, 'reason', 'The legal review queue is for the Superintendent, chiefs and legal role holders.');
  end if;
  return jsonb_build_object('allowed', true, 'baseline', current_legal_baseline(), 'items',
    coalesce((select jsonb_agg(to_jsonb(q) order by q.age_days desc, q.item_key) from _legal_review_queue() q
               where p_status is null or q.status = p_status), '[]'));
end $$;

-- Open a task for an item and assign it (legal counsel, the RMO, the privacy officer…). Uses the one task engine.
create or replace function assign_legal_review(p_item_key text, p_assignees uuid[], p_due date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); q record; tid uuid; a uuid;
begin
  if not _legal_overseer(me) then return refuse('core.legal_review.assign', 'Only the Superintendent, chiefs and legal role holders assign legal review.', p_item_key); end if;
  select * into q from _legal_review_queue() x where x.item_key = p_item_key;
  if q.item_key is null then return jsonb_build_object('allowed', false, 'reason', 'That isn''t on the legal review queue.'); end if;
  if q.kind not in ('rule', 'conflict', 'setting') then
    return jsonb_build_object('allowed', false, 'reason', 'Court orders and 18th-birthday reviews are worked from their own records.');
  end if;
  if coalesce(cardinality(p_assignees), 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Assign at least one person.'); end if;
  foreach a in array p_assignees loop
    if not exists (select 1 from people where id = a and active and level between 1 and 5) then
      return jsonb_build_object('allowed', false, 'reason', 'Assign district staff.');
    end if;
  end loop;
  insert into tasks (kind, title, details, due, created_by)
  values ('legal_review', 'Legal review: ' || q.title, format('%s. Basis: %s. Queue item %s.', q.title, q.citation, p_item_key), p_due, me)
  returning id into tid;
  foreach a in array p_assignees loop
    insert into task_assignments (task_id, assignee, assigned_by) values (tid, a, me);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', a), null);
  end loop;
  insert into legal_review_items (item_key, task) values (p_item_key, tid)
  on conflict (org_id, item_key) do update set task = excluded.task, status = 'open';
  perform write_audit('core.legal_review.assign', 'Allowed', p_item_key);
  return jsonb_build_object('allowed', true, 'task', tid);
end $$;

-- Counsel or the privacy officer records the district's answer. It informs people; it changes no rule or setting.
create or replace function answer_legal_review(p_item_key text, p_answer text, p_reference text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); q record;
begin
  if not (_holds_legal_role(me, 'legal_counsel') or _holds_legal_role(me, 'privacy_officer')) then
    return refuse('core.legal_review.answer', 'Legal counsel or the privacy officer answers legal review questions.', p_item_key);
  end if;
  select * into q from _legal_review_queue() x where x.item_key = p_item_key;
  if q.item_key is null or q.kind not in ('rule', 'conflict') then
    return jsonb_build_object('allowed', false, 'reason', 'Answer rules and conflicts here. Settings are decided through a legal configuration change.');
  end if;
  if coalesce(trim(p_answer), '') = '' or coalesce(trim(p_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Write the answer and cite the memo or opinion it comes from.');
  end if;
  insert into legal_review_items (item_key, status, answer, reference, answered_by, answered_at)
  values (p_item_key, 'answered', p_answer, p_reference, me, now())
  on conflict (org_id, item_key) do update set status = 'answered', answer = excluded.answer, reference = excluded.reference,
    answered_by = me, answered_at = now();
  update task_assignments set status = 'Done', completed_at = now()
   where task_id = (select task from legal_review_items where item_key = p_item_key) and status = 'Assigned';
  update tasks set status = 'Closed' where id = (select task from legal_review_items where item_key = p_item_key);
  perform write_audit('core.legal_review.answer', 'Allowed', p_item_key);
  return jsonb_build_object('allowed', true,
    'note', 'Recorded. The rule''s status in the baseline is unchanged until the knowledge base is updated through its governance procedure.');
end $$;

-- Queue analytics: what is open, how old, and how fast answers come
create or replace function legal_review_analytics() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _legal_overseer(current_person_id()) then
    return jsonb_build_object('allowed', false, 'reason', 'The legal review queue is for the Superintendent, chiefs and legal role holders.');
  end if;
  return jsonb_build_object('allowed', true, 'baseline', current_legal_baseline(),
    'by_kind', coalesce((select jsonb_object_agg(kind, x) from (
        select kind, jsonb_build_object('open', count(*) filter (where status = 'open'), 'answered', count(*) filter (where status <> 'open'),
               'oldest_open_days', max(age_days) filter (where status = 'open'),
               'median_days_to_answer', percentile_cont(0.5) within group (order by (answered_at::date - opened_at::date))
                                          filter (where answered_at is not null)) x
          from _legal_review_queue() group by kind) k), '{}'),
    'assigned', coalesce((select jsonb_agg(jsonb_build_object('assignee', p.full_name, 'open', n) order by n desc) from (
        select a.assignee, count(*) n from legal_review_items i join task_assignments a on a.task_id = i.task
         where i.status = 'open' and a.status = 'Assigned' group by a.assignee) s join people p on p.id = s.assignee), '[]'));
end $$;

-- ===========================================================================
-- 3. The compliance dashboard: every number with its basis and the records behind it
-- ===========================================================================
create or replace function _legal_dashboard_rows(p_key text) returns table (id text, title text, detail text, since timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  case p_key
  when 'review_queue_open' then
    return query select q.item_key, q.title, q.citation, q.opened_at from _legal_review_queue() q where q.status = 'open';
  when 'settings_needing_counsel' then
    return query select q.item_key, q.title, q.citation, q.opened_at from _legal_review_queue() q where q.kind = 'setting' and q.status = 'open';
  when 'legal_changes_pending' then
    return query select v.id::text, v.setting_key, v.change_reason, v.proposed_at from legal_config_versions v where v.status = 'pending_approval';
  when 'holds_active' then
    return query select h.id::text, format('H-%s %s', h.hold_no, h.matter_name), h.matter_type, h.date_initiated::timestamptz from legal_holds h where h.status = 'active';
  when 'hold_reviews_due' then
    return query select h.id::text, format('H-%s %s', h.hold_no, h.matter_name), 'Review due ' || h.next_review_date, h.date_initiated::timestamptz
      from legal_holds h where h.status = 'active' and h.next_review_date <= current_date;
  when 'hold_notices_unacknowledged' then
    return query select n.id::text, format('H-%s %s', h.hold_no, h.matter_name), p.full_name, n.sent_at
      from legal_hold_notices n join legal_holds h on h.id = n.hold_id join people p on p.id = n.custodian
     where n.acknowledged_at is null and h.status = 'active';
  when 'destruction_awaiting_approval' then
    return query select d.id::text, format('Request %s', d.request_no), d.category, d.requested_at from disposition_requests d where d.status = 'pending_approval';
  when 'destruction_approved_not_done' then
    return query select d.id::text, format('Request %s', d.request_no), d.category, d.approved_at from disposition_requests d where d.status = 'approved';
  when 'court_orders_awaiting_review' then
    return query select o.id::text, format('Order %s', o.order_no), coalesce(o.court, ''), o.uploaded_at from court_orders o
     where o.review_status in ('uploaded', 'under_review', 'ambiguous');
  when 'court_orders_expiring' then
    return query select o.id::text, format('Order %s', o.order_no), 'Expires ' || o.expiration_date, o.uploaded_at from court_orders o
     where o.review_status <> 'superseded' and o.expiration_date is not null
       and o.expiration_date <= current_date + coalesce((legal_value('parents.review_reminder_days') #>> '{}')::int, 30);
  when 'age18_reviews_open' then
    return query select r.id::text, s.local_id, 'Turned 18', r.opened_at from student_rights_reviews r join students s on s.id = r.student where r.status = 'open';
  when 'ai_denied_30_days' then
    return query select a.id::text, coalesce(a.vendor, '') || ' ' || coalesce(a.action, ''), a.reasons::text, a.at from ai_use_log a
     where a.outcome = 'Denied' and a.at >= now() - interval '30 days';
  when 'ai_unclassified' then
    return query select a.id::text, coalesce(a.vendor, '') || ' ' || coalesce(a.use_case, ''), 'Not yet classified', a.at from ai_use_log a
     where a.outcome = 'Allowed' and a.record_status = 'unclassified';
  when 'device_records_to_transfer' then
    return query select d.id::text, d.account_type, d.description, d.reported_at from device_record_reports d where d.transfer_status = 'needed';
  when 'departures_open' then
    return query select d.id::text, p.full_name, 'Last day ' || coalesce(d.last_day::text, 'not set'), d.created_at
      from departure_checklists d join people p on p.id = d.person_id where d.status = 'open';
  when 'baseline_not_enforced' then
    return query select r.rule_id, r.rule_name, r.verification_status || ' · ' || r.citation, null::timestamptz from legal_rules r
     where r.baseline_version = current_legal_baseline() and r.verification_status in ('LEGAL REVIEW REQUIRED', 'UNVERIFIED') and r.superseded_date is null;
  else
    return;
  end case;
end $$;

create or replace function legal_compliance_summary() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare tiles jsonb := '[]'; t record; n int;
begin
  if not _legal_overseer(current_person_id()) then
    return refuse('core.legal_dashboard.view', 'The compliance dashboard is for the Superintendent, chiefs and legal role holders.');
  end if;
  for t in select * from (values
    ('review_queue_open', 'Legal review', 'Open legal questions', 'Needs legal review', 'legal-governance 14'),
    ('settings_needing_counsel', 'Legal review', 'Settings that need a district decision with counsel', 'Needs legal review', 'legal-governance 13'),
    ('legal_changes_pending', 'Configuration', 'Legal setting changes waiting for approval', 'Needs approval', 'legal-governance 12'),
    ('holds_active', 'Legal holds', 'Active legal holds', 'In effect', 'Local Gov''t Code §202.002'),
    ('hold_reviews_due', 'Legal holds', 'Holds due for periodic review', 'Needs review', 'holds.review_interval_days'),
    ('hold_notices_unacknowledged', 'Legal holds', 'Custodians who haven''t acknowledged a hold', 'Needs follow-up', 'Local Gov''t Code §202.002; holds.triggers'),
    ('destruction_awaiting_approval', 'Disposition', 'Destruction requests waiting for approval', 'Needs approval', 'Local Gov''t Code §202.001'),
    ('destruction_approved_not_done', 'Disposition', 'Approved destruction not yet carried out', 'Needs follow-up', 'disposition.approval_matrix'),
    ('court_orders_awaiting_review', 'Parent rights', 'Court orders waiting for review', 'Needs legal review', 'Fam. Code ch. 153; 34 CFR §99.4'),
    ('court_orders_expiring', 'Parent rights', 'Court orders expiring soon', 'Needs review', 'parents.review_reminder_days'),
    ('age18_reviews_open', 'Parent rights', 'Students who turned 18, rights review open', 'Needs legal review', '34 CFR §99.3; Educ. Code §26.002'),
    ('ai_denied_30_days', 'AI governance', 'AI requests refused in the last 30 days', 'For awareness', 'ai.* settings'),
    ('ai_unclassified', 'AI governance', 'AI interactions not yet classified', 'Needs a decision', 'ai.record_classification_policy'),
    ('device_records_to_transfer', 'Devices and accounts', 'Records on personal accounts not yet transferred', 'Needs follow-up', 'Gov''t Code §552.004(b)'),
    ('departures_open', 'Devices and accounts', 'Departure checklists still open', 'Needs follow-up', 'devices.departure_procedure'),
    ('baseline_not_enforced', 'Baseline', 'Rules in this baseline not enforced as law (unverified or needing review)', 'Not enforced', 'legal-governance 14')
  ) x(key, area, label, words, basis) loop
    select count(*) into n from _legal_dashboard_rows(t.key);
    tiles := tiles || jsonb_build_object('key', t.key, 'area', t.area, 'label', t.label, 'count', n,
      'status', case when n = 0 then 'Nothing open' else t.words end, 'basis', t.basis,
      'records', 'legal_dashboard_items(''' || t.key || ''')');
  end loop;
  return jsonb_build_object('allowed', true, 'jurisdiction', district_jurisdiction(), 'baseline', current_legal_baseline(),
    'as_of', now(), 'tiles', tiles,
    'note', 'Counts show open work, not compliance. Each count opens the records behind it.');
end $$;

create or replace function legal_dashboard_items(p_key text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _legal_overseer(current_person_id()) then
    return refuse('core.legal_dashboard.view', 'The compliance dashboard is for the Superintendent, chiefs and legal role holders.', p_key);
  end if;
  return jsonb_build_object('allowed', true, 'key', p_key,
    'items', coalesce((select jsonb_agg(to_jsonb(r) order by r.since nulls last) from _legal_dashboard_rows(p_key) r), '[]'));
end $$;

-- ===========================================================================
-- 4. Grants
-- ===========================================================================
revoke all on function _legal_review_queue(), _legal_dashboard_rows(text) from public, anon, authenticated;
grant execute on function _legal_overseer(uuid) to authenticated;   -- the read policy calls it
revoke all on function set_district_jurisdiction(text, text), legal_review_queue(text), assign_legal_review(text, uuid[], date),
  answer_legal_review(text, text, text), legal_review_analytics(), legal_compliance_summary(), legal_dashboard_items(text) from public, anon;
grant execute on function set_district_jurisdiction(text, text), legal_review_queue(text), assign_legal_review(text, uuid[], date),
  answer_legal_review(text, text, text), legal_review_analytics(), legal_compliance_summary(), legal_dashboard_items(text),
  district_jurisdiction() to authenticated;

select _hand_functions_to_app();
