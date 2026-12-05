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

  -- Phase 2. Seven trustees, the record of the previous meeting, its draft minutes, and three open directives:
  -- one overdue, one nobody owns, one due to report back at the next meeting.
  if to_regclass('board_members') is not null then
    declare tr uuid[]; mo uuid; i1 uuid; i2 uuid; i3 uuid; pa uuid; pi uuid;
    begin
      insert into board_members (name, office, seat, sample, org_id)
      select v.n || ' (demo)', v.o, 'Position ' || v.k, true, t from (values (1, 'Elena Whitfield', 'President'), (2, 'Marcus Oyelaran', 'Vice President'), (3, 'Priya Nandakumar', 'Secretary'), (4, 'Thomas Bergstrom', 'Trustee'),
        (5, 'Renata Solis', 'Trustee'), (6, 'Calvin Ashworth', 'Trustee'), (7, 'Imani Delacroix', 'Trustee')) v(k, n, o);
      select array_agg(id order by seat) into tr from board_members where org_id = t;
      select id into pa from agenda_sections where meeting = prev and kind = 'action'; select id into pi from agenda_sections where meeting = prev and kind = 'information';
      insert into agenda_items (title, action_type, department, summary, recommendation, amount, meeting, section, position, status, sample, created_by, org_id) values
        ('Food service equipment replacement (demo)', 'approval', 'Child Nutrition', 'Sample item.', 'Approve the purchase as presented.', 318000, prev, pa, 1, 'Ready', true, spec, t) returning id into i1;
      insert into agenda_items (title, action_type, department, summary, recommendation, meeting, section, position, status, sample, created_by, org_id) values
        ('Transportation routing software contract (demo)', 'approval', 'Transportation', 'Sample item.', 'Approve the contract as presented.', prev, pa, 2, 'Ready', true, spec, t) returning id into i2;
      insert into agenda_items (title, action_type, department, summary, meeting, section, position, status, outcome, outcome_note, sample, created_by, org_id) values
        ('Bond program update (demo)', 'information', 'Construction and Capital Projects', 'Sample item.', prev, pi, 1, 'Ready', 'Presented', 'The Board received the update and asked for a schedule of remaining projects.', true, spec, t) returning id into i3;
      insert into meeting_attendance (meeting, member, present, org_id) select prev, x, x <> tr[7], t from unnest(tr) x;
      insert into board_motions (meeting, item, motion, moved_by, seconded_by, outcome, sample, recorded_by, recorded_at, org_id) values (prev, i1, 'Approve the food service equipment purchase as presented.', tr[2], tr[5], 'Carried', true, spec, now() - interval '23 days', t) returning id into mo;
      insert into board_votes (motion, member, vote, org_id) select mo, x, case when x = tr[7] then 'Absent' else 'Aye' end, t from unnest(tr) x;
      insert into board_motions (meeting, item, motion, moved_by, seconded_by, outcome, note, sample, recorded_by, recorded_at, org_id) values (prev, i2, 'Table the routing software contract until administration returns with a cost comparison.', tr[4], tr[6], 'Carried',
        'Trustees asked how the proposed contract compares with the current one over five years.', true, spec, now() - interval '23 days' + interval '10 minutes', t) returning id into mo;
      insert into board_votes (motion, member, vote, org_id) select mo, x, case when x = tr[7] then 'Absent' when x = tr[1] then 'No' else 'Aye' end, t from unnest(tr) x;
      insert into meeting_minutes (meeting, body, drafted_by, org_id) values (prev, _gov_minutes_text(prev), spec, t);
      insert into board_directives (meeting, item, motion, description, department, responsible, due_on, report_meeting, status, sample, created_by, org_id) values
        (prev, i2, mo, 'Administration to return with a five-year cost comparison of the routing software contract (demo)', 'Transportation', spec, current_date + 9, nxt, 'In progress', true, spec, t),
        (prev, i3, null, 'Provide a schedule of the remaining bond projects (demo)', 'Construction and Capital Projects', null, current_date + 20, null, 'Open', true, spec, t),
        (prev, null, null, 'Report on after-school program enrollment by campus (demo)', 'Student Services', sec, current_date - 4, nxt, 'Open', true, spec, t);
    end;
  end if;

  -- Phase 3. A small policy library in invented text: one overdue for review, one with no text on file, one with a
  -- revision waiting for its legal review.
  if to_regclass('board_policies') is not null then
    declare ch uuid := 'd9100000-0000-0000-0000-000000000001'; v1 uuid; pid uuid; x record;
    begin
      for x in select * from (values
        ('BE', 'Local', 'Board meetings (demo)', 'Board Services and Governance', 400, 36,
          E'The Board holds its regular meeting each month at a place and time it sets by resolution.\n\nThe Board President and the Superintendent prepare the agenda together. A trustee may ask for an item by writing to the President ten days before the meeting.\n\nSample text written for this demonstration. It is not a real policy.'),
        ('BBD', 'Local', 'Trustee training and orientation (demo)', 'Board Services and Governance', 900, 24,
          E'Each trustee completes the training the law requires and reports it to the Board Secretary.\n\nThe Board Secretary keeps a record of each trustee''s training and reports on it to the Board once a year.\n\nSample text written for this demonstration. It is not a real policy.'),
        ('CH', 'Local', 'Purchasing and acquisition (demo)', 'Purchasing', 610, 36,
          E'The Board delegates to the Superintendent the authority to make budgeted purchases below the amount the Board sets.\n\nA purchase above that amount comes to the Board for approval before the district commits to it.\n\nThe Superintendent reports purchases made under this delegation to the Board each quarter.\n\nSample text written for this demonstration. It is not a real policy.'),
        ('CV', 'Local', 'Facilities construction (demo)', 'Construction and Capital Projects', 1300, 36,
          E'A change order that raises a project''s Board-approved budget comes to the Board before the work proceeds.\n\nThe administration reports on each bond project to the Board twice a year.\n\nSample text written for this demonstration. It is not a real policy.'),
        ('DEC', 'Local', 'Leaves and absences (demo)', 'Human Resources', 200, 36, null),
        ('FFA', 'Local', 'Student wellness (demo)', 'Student Services', 1000, 36,
          E'The district''s wellness plan is reviewed with the health advisory council each year.\n\nSample text written for this demonstration. It is not a real policy.'),
        ('GF', 'Local', 'Public complaints (demo)', 'Communications', 500, 36,
          E'A member of the public brings a complaint first to the administrator closest to the matter.\n\nA complaint not resolved there may be appealed in writing within fifteen days.\n\nSample text written for this demonstration. It is not a real policy.')
        ) v(code, kind, title, dept, age, cycle, body)
      loop
        insert into board_policies (id, code, kind, title, department, review_months, last_reviewed_on, next_review_on, sample, created_by, org_id)
          values (case when x.code = 'CH' then ch else gen_random_uuid() end, x.code, x.kind, x.title, x.dept, x.cycle, current_date - x.age, (current_date - x.age + make_interval(months => x.cycle))::date, true, spec, t) returning id into pid;
        insert into policy_versions (policy, version_no, body, adopted_on, source_note, filed_by, org_id) values (pid, 1, x.body, current_date - x.age, 'Demo policy manual', spec, t);
      end loop;
      select id into v1 from policy_versions where policy = ch;
      insert into policy_revisions (policy, base_version, proposed_body, reason, origin, origin_note, status, sample, drafted_by, org_id) values (ch, v1,
        E'The Board delegates to the Superintendent the authority to make budgeted purchases below the amount the Board sets.\n\nA purchase at or above that amount comes to the Board for approval before the district commits to it.\n\nThe Superintendent reports purchases made under this delegation to the Board each month.\n\nSample text written for this demonstration. It is not a real policy.',
        'Say plainly what happens at the threshold itself, and report monthly instead of quarterly.', 'Audit or review', 'Internal purchasing review (demo)', 'Legal review', true, spec, t);
    end;
  end if;
end $seed$;
