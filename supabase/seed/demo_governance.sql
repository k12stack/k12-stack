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

-- Phase 4 (0170): the held meeting gets a video, timestamps, a closed range, captions loaded from a file, and three closed sections:
-- a private consultation with the attorney (no record required), a section with its certified agenda filed (fingerprint and place
-- only), and a section with no record, which the command center flags. The captions are invented. Three captions that fall inside
-- the closed range are left out by the same rule the server applies to a real file. A separate block so a district that loaded
-- the earlier demo can run it too.
do $seed4$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd9000000-0000-0000-0000-000000000001'; spec uuid := 'd9000000-0000-0000-0000-000000000002';
  prev uuid; rec uuid; tid uuid; sa uuid; sb uuid; sc uuid; cr uuid; m1 uuid; m2 uuid; i1 uuid; i2 uuid; i3 uuid; kept int; total int;
begin
  perform set_config('k12.org', t::text, true);
  select id into prev from board_meetings where org_id = t and status = 'Held' and sample order by meeting_date desc limit 1;
  if prev is null or exists (select 1 from meeting_recordings where meeting = prev) then return; end if;
  update settings set value = '"yes"'::jsonb where org_id = t and key = 'governance_broadcast_applies';

  insert into agenda_sections (meeting, kind, title, position, closed_under, org_id) values
    (prev, 'closed', 'Consultation with the attorney (demo)', 7, 'Tex. Gov''t Code 551.071', t) returning id into sa;
  insert into agenda_sections (meeting, kind, title, position, closed_under, org_id) values
    (prev, 'closed', 'Real property (demo)', 8, 'Tex. Gov''t Code 551.072', t) returning id into sb;
  insert into agenda_sections (meeting, kind, title, position, closed_under, org_id) values
    (prev, 'closed', 'Personnel matter (demo)', 8, 'Tex. Gov''t Code 551.074', t) returning id into sc;
  -- the minutes are drafted from the record, so the draft is rebuilt to say the Board met in closed session
  update meeting_minutes set body = _gov_minutes_text(prev) where meeting = prev and status = 'Draft' and not edited;

  insert into meeting_recordings (meeting, kind, title, source_url, recorded_on, duration_seconds, online_on, note, sample, filed_by, org_id)
    values (prev, 'Video', 'Regular meeting, full video (demo)', 'https://example.com/demo/board-meeting-video', current_date - 24, 7500, current_date - 22,
            'Sample recording. The link is a placeholder; no real video is attached.', true, spec, t) returning id into rec;

  select id into i1 from agenda_items where meeting = prev and title like 'Food service%'; select id into i2 from agenda_items where meeting = prev and title like 'Transportation routing%';
  select id into i3 from agenda_items where meeting = prev and title like 'Bond program%';
  select id into m1 from board_motions where meeting = prev and item = i1; select id into m2 from board_motions where meeting = prev and item = i2;
  insert into recording_marks (recording, kind, at_s, to_s, label, item, motion, created_by, org_id) values
    (rec, 'Item', 1260, null, 'Food service equipment replacement (demo)', i1, null, spec, t),
    (rec, 'Motion', 1980, null, 'Approve the food service equipment purchase as presented.', null, m1, spec, t),
    (rec, 'Item', 2400, null, 'Transportation routing software contract (demo)', i2, null, spec, t),
    (rec, 'Motion', 3300, null, 'Table the routing software contract until administration returns with a cost comparison.', null, m2, spec, t),
    (rec, 'Item', 4200, null, 'Bond program update (demo)', i3, null, spec, t),
    (rec, 'Closed session', 5400, 6900, 'Closed session', null, null, spec, t);

  insert into meeting_transcripts (recording, format, cues, left_out, open_only, note, sample, loaded_by, org_id)
    values (rec, 'WebVTT', 0, 0, false, 'Sample captions, invented for the demo. Not from a real meeting.', true, spec, t) returning id into tid;
  with c(s, en, sp, tx) as (values
    (5, 14, 'Elena Whitfield (demo)', 'The regular meeting of the Board is called to order. A quorum is present.'),
    (14, 32, 'Elena Whitfield (demo)', 'Before we begin, a reminder that the public may address the Board on any agenda item.'),
    (150, 185, 'Public speaker (demo)', 'Thank you for extending the crossing guard program near the elementary campus. Families notice the difference every morning.'),
    (600, 640, 'Superintendent (demo)', 'The consent agenda includes routine budget transfers and the monthly financial report.'),
    (1260, 1300, 'Superintendent (demo)', 'The first action item is the food service equipment replacement. Several walk-in coolers have reached the end of their service life.'),
    (1300, 1350, 'Child Nutrition director (demo)', 'Replacing them before summer avoids the risk of losing refrigerated stock and keeps every campus kitchen compliant.'),
    (1350, 1400, 'Renata Solis (demo)', 'How does the cost compare with the quotes we reviewed last spring?'),
    (1400, 1450, 'Child Nutrition director (demo)', 'The total is within the budget the Board adopted, and the vendor was selected through a competitive process.'),
    (1980, 2010, 'Marcus Oyelaran (demo)', 'I move that we approve the food service equipment purchase as presented.'),
    (2010, 2020, 'Renata Solis (demo)', 'Second.'),
    (2020, 2060, 'Elena Whitfield (demo)', 'Is there any discussion? Hearing none, we will vote.'),
    (2400, 2450, 'Superintendent (demo)', 'The next item is the routing software contract for Transportation.'),
    (2450, 2520, 'Thomas Bergstrom (demo)', 'I would like to understand how the proposed contract compares with our current one over five years, including training and support.'),
    (2520, 2580, 'Transportation director (demo)', 'We can prepare a five-year cost comparison. The pricing in front of you covers the first term only.'),
    (3300, 3340, 'Thomas Bergstrom (demo)', 'I move that we table the routing software contract until administration returns with a cost comparison.'),
    (3340, 3350, 'Calvin Ashworth (demo)', 'Second.'),
    (3350, 3400, 'Elena Whitfield (demo)', 'The motion is to table. All in favor, please say aye.'),
    (4200, 4260, 'Superintendent (demo)', 'Next is an update on the bond program. Three projects are in construction and two are in design.'),
    (4260, 4330, 'Construction director (demo)', 'The schedule for the remaining bond projects will be ready next month. We are tracking cost against the approved budget.'),
    (4330, 4400, 'Priya Nandakumar (demo)', 'Please include the calendar of remaining projects and the contingency balance in the next report.'),
    (4400, 4460, 'Calvin Ashworth (demo)', 'Will the tax rate discussion later this year change how we sequence the bond projects?'),
    (4460, 4520, 'Superintendent (demo)', 'Not at this time. We will bring any change to the Board before the tax rate is set.'),
    (5400, 5460, null, 'A sample caption inside the closed range.'),
    (5600, 5650, null, 'A sample caption inside the closed range.'),
    (6800, 6850, null, 'A sample caption inside the closed range.'),
    (6900, 6930, 'Elena Whitfield (demo)', 'The Board has returned to open session.'),
    (7100, 7140, 'Elena Whitfield (demo)', 'Seeing no further business, the meeting is adjourned.'))
  insert into transcript_segments (transcript, start_s, end_s, speaker, body, original_body)
    select tid, s, en, sp, tx, tx from c where not _gov_in_closed(rec, s, en);
  select count(*) into kept from transcript_segments where transcript = tid;
  total := 27;
  update meeting_transcripts set cues = kept, left_out = total - kept where id = tid;

  -- the certified agenda of the real-property section is filed as a fingerprint and a place; the file itself is not in K12 Stack
  insert into closed_session_records (meeting, section, record_kind, sha256, kept_at, kept_until, note, sample, filed_by, org_id)
    values (prev, sb, 'Certified agenda', encode(sha256(convert_to('demo certified agenda, not a real file', 'UTF8')), 'hex'), 'Board Services vault, shelf 3 (demo)',
            (select meeting_date + interval '2 years' from board_meetings where id = prev)::date, 'Sample record. The fingerprint is of an invented text; there is no file.', true, sec, t) returning id into cr;
  insert into closed_session_log (record, person, action, purpose, logged_at, org_id) values
    (cr, sec, 'Filed', null, now() - interval '20 days', t), (cr, sec, 'Opened', 'Confirm the kept-until date with counsel (demo)', now() - interval '6 days', t);
end $seed4$;

-- Phase 5 (0171): the previous meeting's agenda went out before it was held and a packet was published to the trustees; the
-- trustees have sign-in emails and oath dates; two of them asked questions; training is partly recorded. Sample data throughout:
-- the emails end in .example and nobody can sign in with them. A separate block so a district that loaded the earlier demo can run it.
do $seed5$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  spec uuid := 'd9000000-0000-0000-0000-000000000002';
  prev uuid; nxt uuid; av int; pk uuid; txt text; req uuid; tr uuid[]; closed_n int; open_n int;
begin
  if to_regclass('board_packets') is null then return; end if;
  perform set_config('k12.org', t::text, true);
  select id into prev from board_meetings where org_id = t and status = 'Held' and sample order by meeting_date desc limit 1;
  if prev is null or exists (select 1 from board_packets where meeting = prev) then return; end if;
  select id into nxt from board_meetings where org_id = t and status <> 'Held' and meeting_date >= current_date order by meeting_date limit 1;

  -- the agenda a person published three days before the meeting, then the packet built from it and published to the trustees
  if not exists (select 1 from agenda_versions where meeting = prev) then
    insert into agenda_versions (meeting, version, body, note, published_by, published_at, org_id)
      select prev, 1, _gov_agenda_text(prev), 'Sample agenda for the demo.', spec, (meeting_date - 3)::timestamptz + interval '10 hours', t from board_meetings where id = prev;
  end if;
  select max(version) into av from agenda_versions where meeting = prev;
  select count(*) filter (where s.kind = 'closed' or i.action_type = 'closed'), count(*) filter (where coalesce(s.kind, '') <> 'closed' and i.action_type <> 'closed') into closed_n, open_n
    from agenda_items i left join agenda_sections s on s.id = i.section where i.meeting = prev and i.status <> 'Withdrawn';
  if open_n > 0 then
    insert into board_packets (meeting, version, agenda_version, status, closed_left_out, note, built_by, built_at, published_by, published_at, sample, org_id)
      select prev, 1, av, 'Published', closed_n, 'Sample packet for the demo.', spec, (meeting_date - 3)::timestamptz + interval '11 hours', spec, (meeting_date - 3)::timestamptz + interval '12 hours', true, t
        from board_meetings where id = prev returning id into pk;
    insert into board_packet_items (packet, position, item, section_title, title, action_type, summary, background, recommendation, amount, funding_source, documents, org_id)
      select pk, row_number() over (order by coalesce(s.position, 9999), i.position, i.created_at), i.id, s.title, i.title, i.action_type, i.summary, i.background, i.recommendation, i.amount, i.funding_source, '[]'::jsonb, t
        from agenda_items i left join agenda_sections s on s.id = i.section
       where i.meeting = prev and i.status <> 'Withdrawn' and coalesce(s.kind, '') <> 'closed' and i.action_type <> 'closed';
    select string_agg(concat_ws('|', position, title, coalesce(summary, ''), coalesce(background, ''), coalesce(recommendation, ''), coalesce(amount::text, ''), coalesce(funding_source, ''), documents::text), E'\n' order by position)
      into txt from board_packet_items where packet = pk;
    update board_packets set fingerprint = encode(sha256(convert_to(concat(prev::text, ':', av, ':', coalesce(txt, '')), 'UTF8')), 'hex') where id = pk;
  end if;

  -- trustees: a sign-in email each (.example, so nobody can use it), and oath dates that show each state of the 90-day course
  select array_agg(id order by seat) into tr from board_members where org_id = t and sample;
  if coalesce(array_length(tr, 1), 0) >= 7 then
    update board_members m set email = lower(regexp_replace(split_part(m.name, ' (demo)', 1), '[^A-Za-z]+', '.', 'g')) || '@trustees.example',
      oath_on = case m.id when tr[1] then current_date - 400 when tr[2] then current_date - 400 when tr[3] then current_date - 300 when tr[4] then current_date - 100
                          when tr[5] then current_date - 60 when tr[6] then current_date - 20 else null end
     where m.id = any (tr);
    insert into trustee_training (member, requirement_key, completed_on, hours, provider, sample, recorded_by, org_id)
      select x, 'tx.oma.training', (select oath_on + 20 from board_members where id = x), 1.5, 'Regional education service center (demo)', true, spec, t from unnest(tr[1:3]) x;
    insert into board_training_requirements (name, hours, due_days_after_oath, basis, created_by, org_id)
      values ('Annual board ethics briefing (demo)', 1, 365, 'The district''s own board policy, invented for the demo.', spec, t) returning id into req;
    insert into trustee_training (member, requirement_key, completed_on, hours, provider, sample, recorded_by, org_id)
      values (tr[1], 'district.' || req, current_date - 120, 1, 'District counsel (demo)', true, spec, t);
    if pk is not null then insert into board_packet_reads (packet, member, org_id) select pk, x, t from unnest(tr[1:3]) x; end if;

    -- one question waiting for an answer, one answered. The answer goes to every trustee.
    insert into trustee_questions (meeting, asked_by, question, asked_at, status, sample, org_id)
      values (nxt, tr[4], 'Can staff show the five-year cost of the routing software contract beside the current contract? (demo)', now() - interval '9 days', 'Asked', true, t);
    insert into trustee_questions (meeting, asked_by, question, asked_at, status, answer, answered_by, answered_at, sample, org_id)
      values (nxt, tr[6], 'Will the tax rate discussion change how the remaining bond projects are sequenced? (demo)', now() - interval '12 days', 'Answered',
              'Not at this time. Staff will bring any change to the Board before the tax rate is set. (demo)', spec, now() - interval '10 days', true, t);
  end if;

  -- the demo district shows its public page: this is the demo's choice, not a default. A real district starts with it closed.
  update settings set value = '"portal"'::jsonb where org_id = t and key = 'governance_public_mode';
end $seed5$;

-- Phase 6 (0172): three recorded changes, all invented and labelled as samples. None is a real bill, rule or update:
-- a verified enacted law whose assessment is with legal review and whose words appear in two adopted policies, a proposed
-- bill nobody has verified, and a model policy update from the association, which can never be verified.
do $seed6$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd9000000-0000-0000-0000-000000000001'; spec uuid := 'd9000000-0000-0000-0000-000000000002';
  c1 uuid; c3 uuid; i1 uuid;
begin
  if to_regclass('governance_changes') is null then return; end if;
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from governance_changes where org_id = t) then return; end if;
  insert into governance_changes (kind, source, reference, title, summary, source_url, read_on, effective_on, match_terms, topics, status, verified_by, verified_at, sample, recorded_by, org_id)
    values ('Enacted law', 'tx.legislature', 'SB 0000 (sample)', 'A sample act on purchasing authority (demo, not a real bill)',
            'Invented for the demo: changes how a board delegates purchasing authority. Not a real law.', 'https://capitol.texas.gov', current_date - 6, current_date + 45,
            '{budgeted purchases,regular meeting}', '{Purchasing,Board responsibilities}', 'Verified', sec, now() - interval '5 days', true, spec, t) returning id into c1;
  insert into governance_changes (kind, source, reference, title, summary, source_url, read_on, match_terms, topics, sample, recorded_by, org_id)
    values ('Proposed legislation', 'tx.legislature', 'HB 0000 (sample)', 'A sample bill on meeting notice (demo, not a real bill)', 'Invented for the demo. As filed; it may change or fail.',
            'https://capitol.texas.gov', current_date - 2, '{regular meeting}', '{Open meetings}', true, spec, t);
  insert into governance_changes (kind, source, reference, title, summary, source_url, read_on, match_terms, topics, sample, recorded_by, org_id)
    values ('Model policy update', 'tx.tasb', 'Update 000 (sample)', 'A sample model policy update (demo, not a real update)', 'Invented for the demo. An association''s suggestion, not law.',
            'https://www.tasb.org', current_date - 9, '{change order}', '{Construction}', true, spec, t) returning id into c3;
  insert into governance_policy_findings (policy, policy_version, kind, change, matched, passage, sample, org_id)
    select m.policy, m.version, 'Cites a changed law', c1, m.term, m.passage, true, t from _gov_policy_matches(c1) m;
  insert into governance_impacts (change, departments, workflows, board_action, assessment, recommended, status, sample, drafted_by, org_id)
    values (c1, '{Purchasing,Board Services}', 'Purchase approvals above the Board''s amount', 'Yes',
            'Sample assessment: the Board''s delegation of purchasing authority in CH (Local) would need to be restated before the effective date.',
            'Draft a revision of CH (Local) and bring it to the Board.', 'Legal review', true, spec, t) returning id into i1;
  insert into governance_impact_policies (impact, policy, how, matched, passage, org_id)
    select i1, m.policy, 'Matched on words', m.term, m.passage, t from _gov_policy_matches(c1) m;
  insert into governance_impacts (change, board_action, assessment, status, sample, drafted_by, org_id)
    values (c3, 'Not known', 'Sample assessment: compare the association''s suggested wording with CV (Local). It is a suggestion, not law.', 'Draft', true, spec, t);
end $seed6$;

-- Phase 7 (0173): a few priorities for the workspace. Sample data; the briefings and the risk radar need no seed of their
-- own, they are assembled from everything above.
do $seed7$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; sec uuid := 'd9000000-0000-0000-0000-000000000001'; nxt uuid;
begin
  if to_regclass('governance_priorities') is null then return; end if;
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from governance_priorities where org_id = t) then return; end if;
  select id into nxt from board_meetings where org_id = t and status in ('Planned', 'Posted') and meeting_date >= current_date order by meeting_date limit 1;
  insert into governance_priorities (kind, title, department, owner, due_on, target_meeting, note, sample, created_by, org_id) values
    ('Board priority', 'Third-grade reading (demo)', 'Curriculum and Instruction', sec, current_date + 40, null, 'Sample: report progress to the Board each quarter.', true, sec, t),
    ('Major project', 'Bond program: the new elementary school (demo)', 'Construction and Capital Projects', sec, current_date + 12, nxt, 'Sample: guaranteed maximum price comes to the Board.', true, sec, t),
    ('Upcoming decision', 'Adopt next year''s instructional calendar (demo)', 'Curriculum and Instruction', sec, current_date - 3, nxt, 'Sample: the date has passed, so it shows on the radar.', true, sec, t);
end $seed7$;
