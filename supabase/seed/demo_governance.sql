-- Demo district: the Board and Governance Stack, phase 1. Synthetic only; never run in a real district.
-- Run after demo.sql. Every row here is marked `sample`, and the screens label it "Sample data".
-- Shows a Monday morning: a regular meeting nine days out with most items ready, one change order missing its
-- documents, two items awaiting legal review and one missing its funding source; four purchasing items in the
-- pipeline, on no agenda; and a governance calendar with one overdue report, one obligation nobody owns, and a
-- review prompted by the three-business-day notice rule.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd9000000-0000-0000-0000-000000000001'; spec uuid := 'd9000000-0000-0000-0000-000000000002';
  prev uuid; nxt uuid; later uuid; s_act uuid; s_con uuid; s_inf uuid; s_dis uuid; it uuid; doc uuid; r record; n int := 0;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('board_services', 'Board Services and Governance', 'department', 'cos', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('board_services', 'governance', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'governance') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (sec, 'Marisol Reyes', 'Board Secretary', 3, 'marisol.reyes@demo.example', true, t), (spec, 'Devon Abara', 'Board Services Specialist', 2, 'devon.abara@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = sec where org_id = t and id = 'board_services';
  insert into role_assignments (person_id, department_id, role, org_id) values (sec, 'board_services', 'Director', t), (spec, 'board_services', 'Specialist', t) on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'board_services' where org_id = t and action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('board_secretary', 'Board and Governance Stack', 'Open the command center: what the next meeting still needs, what is in the pipeline, and what is coming in the next 180 days.', sec, 97, 'governance', 'Board Secretary', true),
    ('board_specialist', 'Board and Governance Stack', 'Build the agenda: place items, see what each is missing, plan the calendar.', spec, 98, 'governance', 'Board Services Specialist', false)
  on conflict (key) do nothing;
  if exists (select 1 from board_meetings where org_id = t) then return; end if;

  insert into board_meetings (kind, meeting_date, starts_at, place, status, version, sample, created_by, org_id) values ('Regular', current_date - 24, '18:00', 'Board room, central administration building (demo)', 'Held', 1, true, spec, t) returning id into prev;
  insert into board_meetings (kind, meeting_date, starts_at, place, sample, created_by, org_id) values ('Regular', current_date + 9, '18:00', 'Board room, central administration building (demo)', true, spec, t) returning id into nxt;
  insert into board_meetings (kind, meeting_date, starts_at, place, sample, created_by, org_id) values ('Regular', current_date + 37, '18:00', 'Board room, central administration building (demo)', true, spec, t) returning id into later;
  for r in select m, k, ti, p from (values (nxt), (later), (prev)) a(m), (values ('opening', 'Call to order', 1), ('public comment', 'Public comment', 2), ('consent', 'Consent agenda', 3), ('action', 'Action items', 4),
             ('discussion', 'Discussion items', 5), ('information', 'Information and reports', 6), ('closing', 'Adjournment', 9)) b(k, ti, p) loop
    insert into agenda_sections (meeting, kind, title, position, org_id) values (r.m, r.k, r.ti, r.p, t);
  end loop;
  select id into s_act from agenda_sections where meeting = nxt and kind = 'action'; select id into s_con from agenda_sections where meeting = nxt and kind = 'consent';
  select id into s_inf from agenda_sections where meeting = nxt and kind = 'information'; select id into s_dis from agenda_sections where meeting = nxt and kind = 'discussion';

  -- items on the next meeting. state: R ready, D no documents, L awaiting legal review, F no funding source
  for r in select * from (values
      ('Minutes of the previous regular meeting (demo)', 'consent', 'Board Services', null::numeric, 'R', 'Approve the minutes as presented.'),
      ('Monthly financial report (demo)', 'consent', 'Finance', null, 'R', 'Accept the report as presented.'),
      ('Custodial supplies contract renewal (demo)', 'consent', 'Maintenance', 182000, 'R', 'Approve the one-year renewal as presented.'),
      ('Chromebook refresh, grades 6 to 8 (demo)', 'approval', 'Information Technology', 640000, 'R', 'Approve the purchase as presented.'),
      ('Quarterly investment report (demo)', 'information', 'Finance', null, 'R', null),
      ('Bond program update (demo)', 'information', 'Construction and Capital Projects', null, 'R', null),
      ('Change order 4, Founders High science wing (demo)', 'approval', 'Construction and Capital Projects', 96500, 'D', 'Approve the change order as presented.'),
      ('Interlocal agreement for shared transportation services (demo)', 'approval', 'Transportation', 0, 'L', 'Approve the agreement as presented.'),
      ('Revision to local policy on facility use (demo)', 'approval', 'Board Services', null, 'L', 'Approve the revision on first reading.'),
      ('Athletic turf replacement, Lakeview Middle (demo)', 'approval', 'Maintenance', 410000, 'F', 'Approve the award as recommended.'),
      ('Attendance boundary study (demo)', 'discussion', 'Student Services', null, 'R', null))
      v(title, typ, dept, amt, st, rec) loop
    n := n + 1;
    insert into agenda_items (title, action_type, department, summary, recommendation, amount, funding_source, procurement_method, needs_legal_review, legal_reviewed_at, legal_note, exec_reviewed_at, meeting, section, position, status, sample, created_by, requested_by, org_id)
      values (r.title, r.typ, r.dept, 'Sample item for the demonstration district.', r.rec, nullif(r.amt, 0), case when coalesce(r.amt, 0) > 0 and r.st <> 'F' then 'General fund (demo)' end,
        case when coalesce(r.amt, 0) > 0 then 'Cooperative contract (demo)' end, r.st = 'L', null, null, case when r.typ in ('approval', 'consent') then now() - interval '2 days' end,
        nxt, case r.typ when 'consent' then s_con when 'approval' then s_act when 'information' then s_inf else s_dis end, n, case when r.st = 'R' then 'Ready' else 'In preparation' end, true, spec, spec, t) returning id into it;
    if r.st <> 'D' and r.typ in ('approval', 'consent') then
      insert into documents (title, kind, sha256, org_id) values (r.title || ': backup (demo).pdf', 'board_item', encode(sha256(('demo gov ' || n)::bytea), 'hex'), t) returning id into doc;
      insert into agenda_item_documents (item, document, added_by, org_id) values (it, doc, spec, t);
    end if;
  end loop;

  -- the pipeline: four purchasing items a rule proposed, on no agenda yet
  insert into agenda_items (title, action_type, department, amount, recommendation, status, source_kind, source_ref, basis, sample, org_id)
  select v.title, 'approval', 'Purchasing', v.amt, v.rec, 'Proposed', v.kind, v.ref, format('The %s is $%s, at or above the district''s Board approval threshold of $%s.', v.what, to_char(v.amt, 'FM999,999,999,990'), to_char(board_threshold(), 'FM999,999,999,990')), true, t
    from (values ('Contract award: solicitation DEMO-SOL-21, district-wide copier lease (demo)', 212000::numeric, 'solicitation', 'DEMO-SOL-21', 'award', 'Approve the award as recommended.'),
                 ('Contract award: solicitation DEMO-SOL-22, HVAC controls service (demo)', 148500, 'solicitation', 'DEMO-SOL-22', 'award', 'Approve the award as recommended.'),
                 ('Purchase DEMO-REQ-880, school bus tires (demo)', 87400, 'requisition', 'DEMO-REQ-880', 'purchase', 'Approve the purchase as presented.'),
                 ('Purchase DEMO-REQ-893, classroom furniture (demo)', 126000, 'requisition', 'DEMO-REQ-893', 'purchase', 'Approve the purchase as presented.')) v(title, amt, kind, ref, what, rec)
   where board_threshold() is not null and v.amt >= board_threshold();

  insert into governance_obligations (requirement, title, category, due_on, responsible, department, target_meeting, status, repeats_months, note, sample, created_by, org_id) values
    (null, 'Budget development: department requests due (demo)', 'Budget and tax rate', current_date + 18, sec, 'Finance', null, 'In preparation', 12, null, true, spec, t),
    ('tx.unread.investment_policy', 'Investment policy review (demo)', 'Investments', current_date + 37, sec, 'Finance', later, 'Planned', 12, null, true, spec, t),
    ('tx.unread.annual_audit', 'Annual financial report presented to the Board (demo)', 'Finance and audit', current_date + 9, sec, 'Finance', nxt, 'In preparation', 12, null, true, spec, t),
    (null, 'Custodial services contract ends: renew or rebid (demo)', 'Purchasing and contracts', current_date + 52, spec, 'Maintenance', null, 'Planned', null, null, true, spec, t),
    ('tx.oma.notice_time', 'Review Board operating procedures against the three-business-day notice rule (demo)', 'Policy', current_date + 30, null, 'Board Services', null, 'Planned', null,
       'The notice requirement reads "at least three business days before the scheduled date of the meeting". Check local procedures that state a different period.', true, spec, t),
    (null, 'Annual report on facility use fees: not yet submitted (demo)', 'Plans and reports', current_date - 6, spec, 'Facility Rentals', nxt, 'Planned', 12, null, true, spec, t),
    ('tx.unread.trustee_training', 'Trustee training hours reported (demo)', 'Board training', current_date + 75, sec, 'Board Services', null, 'Planned', 12, null, true, spec, t),
    ('tx.unread.supt_evaluation', 'Superintendent evaluation (demo)', 'Superintendent evaluation', current_date + 120, sec, 'Board Services', null, 'Planned', 12, null, true, spec, t);
end $seed$;
