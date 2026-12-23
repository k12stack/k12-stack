-- Demo district: papers trustees can open, the policy page, grievances, and the records officer's desk (0362 to 0364).
-- Synthetic only; never run in a real district. Run after demo_governance.sql, demo_public_information.sql and demo_campus.sql.
--   A Board workshop two weeks out has a published packet with two papers to open (app/samples/board-*.pdf,
--   scripts/build-board-samples.py) and one closed-session paper released to two trustees.
--   Five of the seven policies are on the public page. Grievances are taken on the public page: this is the demo's choice,
--   as is giving trustees closed-session papers. A real district starts with both off.
--   Four grievances: one the principal of Riverbend hears, one that names a principal and went over their head, one decided
--   with the days to appeal running, one at the Board.
--   Records: Marisol Reyes is the records management officer and Schedule GR is recorded as adopted. Three old files are
--   due, one is under a hold, one request waits for the records officer, one was carried out and has a paper box to confirm.
-- Adds rows, and turns on the three choices above. Safe to run again.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd9000000-0000-0000-0000-000000000001'; spec uuid := 'd9000000-0000-0000-0000-000000000002'; pio uuid := 'd7000000-0000-0000-0000-000000000001'; isaac uuid := 'd7000000-0000-0000-0000-000000000002';
  counsel uuid := 'd0000000-0000-0000-0000-000000000040'; supt uuid; teacher uuid := 'd0000000-0000-0000-0000-000000000012'; maya uuid := 'd1000000-0000-0000-0000-000000000001'; chief uuid := 'd0000000-0000-0000-0000-000000000002';
  w uuid := 'b7000000-0000-4000-8000-000000000001'; s_dis uuid; s_inf uuid; s_clo uuid; i1 uuid; i2 uuid; i3 uuid; d1 uuid := 'b7000000-0000-4000-8000-0000000000d1'; d2 uuid := 'b7000000-0000-4000-8000-0000000000d2';
  pk uuid; txt text; cp uuid; g jsonb; gid uuid; sid uuid; today date; r uuid; l uuid; h uuid; v int; x record; n int;
begin
  perform set_config('k12.org', t::text, true);
  if to_regclass('disposition_copies') is null then return; end if;
  if not exists (select 1 from board_meetings where org_id = t) or not exists (select 1 from people where id = pio) then raise notice 'Load demo_governance.sql and demo_public_information.sql first; skipping the Board desk.'; return; end if;
  if exists (select 1 from board_meetings where id = w) then return; end if;   -- once only
  today := _gov_today(); select id into supt from people where org_id = t and level = 5 limit 1;
  update settings set value = 'true' where org_id = t and key in ('grievance_intake', 'governance_closed_papers');

  -- ================ the workshop, its agenda as published, and its packet
  insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version, sample, created_by) values (w, 'Workshop', today + 16, '17:30', 'Board room, central administration building (demo)', 'Posted', 1, true, spec);
  insert into agenda_sections (meeting, kind, title, position) values (w, 'opening', 'Call to order', 1), (w, 'public comment', 'Public comment', 2);
  insert into agenda_sections (meeting, kind, title, position) values (w, 'discussion', 'Discussion items', 3) returning id into s_dis;
  insert into agenda_sections (meeting, kind, title, position) values (w, 'information', 'Reports', 4) returning id into s_inf;
  insert into agenda_sections (meeting, kind, title, position, closed_under) values (w, 'closed', 'Real property (demo)', 5, 'Tex. Gov''t Code 551.072') returning id into s_clo;
  insert into agenda_items (title, action_type, department, summary, status, meeting, section, position, sample, created_by) values
    ('Attendance boundary study, the three options (demo)', 'discussion', 'Operations', 'Staff compared three ways to ease crowding at Riverbend Elementary. No action is asked for.', 'Ready', w, s_dis, 1, true, spec) returning id into i1;
  insert into agenda_items (title, action_type, department, summary, status, meeting, section, position, sample, created_by) values
    ('Monthly financial report for the workshop (demo)', 'information', 'Finance', 'Where the general fund stands a third of the way through the year.', 'Ready', w, s_inf, 1, true, spec) returning id into i2;
  insert into agenda_items (title, action_type, department, summary, status, meeting, section, position, sample, created_by) values
    ('A site for a future campus (demo)', 'closed', 'Operations', null, 'Ready', w, s_clo, 1, true, spec) returning id into i3;
  insert into documents (id, title, kind, sha256, storage_path, created_by, created_at) values
    (d1, 'Attendance boundary study (demo)', 'board_item', 'd5a8aa515369d8b8f1124b4cfedff627917d96469c137101f16b7bb63f3abbaa', 'sample:board-boundary-study.pdf', spec, now() - interval '3 days'),
    (d2, 'Monthly financial report (demo)', 'board_item', '4545f3c80c7abdfd1e6d807c69f59b7abc19fd6c8cf493c50668bbf7291a051d', 'sample:board-financial-report.pdf', spec, now() - interval '3 days');
  insert into agenda_item_documents (item, document, added_by) values (i1, d1, spec), (i2, d2, spec);
  insert into agenda_versions (meeting, version, body, note, published_by, published_at) values (w, 1, _gov_agenda_text(w), 'Sample agenda for the demo.', sec, now() - interval '2 days');
  insert into board_packets (meeting, version, agenda_version, status, closed_left_out, note, built_by, built_at, published_by, published_at, sample)
    values (w, 1, 1, 'Published', 1, 'Two papers are attached. Read the boundary study first. (demo)', spec, now() - interval '47 hours', sec, now() - interval '46 hours', true) returning id into pk;
  insert into board_packet_items (packet, position, item, section_title, title, action_type, summary, documents)
    select pk, row_number() over (order by s.position), i.id, s.title, i.title, i.action_type, i.summary,
           (select jsonb_agg(jsonb_build_object('id', d.id, 'title', d.title, 'kind', d.kind, 'sha256', d.sha256)) from agenda_item_documents a join documents d on d.id = a.document where a.item = i.id)
      from agenda_items i join agenda_sections s on s.id = i.section where i.id in (i1, i2);
  select string_agg(concat_ws('|', position, title, coalesce(summary, ''), coalesce(background, ''), coalesce(recommendation, ''), coalesce(amount::text, ''), coalesce(funding_source, ''), documents::text), E'\n' order by position) into txt from board_packet_items where packet = pk;
  update board_packets set fingerprint = encode(sha256(convert_to(concat(w::text, ':', 1, ':', coalesce(txt, '')), 'UTF8')), 'hex') where id = pk;
  insert into board_paper_opens (packet, document, opens) values (pk, d1, 4), (pk, d2, 2);
  insert into board_packet_reads (packet, member) select pk, id from board_members where org_id = t and name like any (array['Marcus%', 'Priya%', 'Imani%']);
  insert into closed_papers (item, title, sha256, path, opens, sample) values (i3, 'Memo on the site (demo)', 'da4c42ed801ba0ddace123b1d6b871d19cbf286d5904a7d813c65ca17de2d6ab', 'sample:board-closed-memo.pdf', 1, true) returning id into cp;
  insert into closed_paper_releases (paper, member, released_by) select cp, id, sec from board_members where org_id = t and name like any (array['Elena%', 'Marcus%']);
  insert into closed_paper_log (paper, person, action, purpose, at) values (cp, sec, 'Released', 'Elena Whitfield, Marcus Oyelaran', now() - interval '1 day');

  -- ================ the public policy page
  update board_policies set public = true, public_by = sec, public_at = now() - interval '20 days' where org_id = t and sample and code in ('BE', 'BBD', 'CH', 'FFA', 'GF');

  -- ================ grievances
  g := _grievance_file(jsonb_build_object('filer_kind', 'Parent or guardian', 'name', 'Jordan Avery (synthetic)', 'phone', '555-0142', 'campus', 'campus_rbe', 'knew_on', today - 20, 'filed_on', today - 4, 'title', 'Pick-up line at Riverbend (demo)',
    'summary', 'The side gate has been locked at dismissal since the start of the month, and families wait in the road. I asked the front office twice and nothing changed.', 'relief', 'Open the side gate at dismissal, or put someone there to direct cars.', 'wants_open', 'Closed'), 'Website', 'parent@families.example');
  g := _grievance_file(jsonb_build_object('filer_kind', 'Community member', 'name', 'Lee Hollis (synthetic)', 'campus', 'campus_lms', 'knew_on', today - 30, 'filed_on', today - 6, 'title', 'How a volunteer application was handled (demo)',
    'summary', 'Marcus Webb turned down my application to volunteer and would not tell me why.', 'relief', 'A written reason, and a fresh look by someone else.'), 'Website', 'lee.hollis@families.example');
  g := _grievance_file(jsonb_build_object('filer_kind', 'Parent or guardian', 'name', 'Sam Okoro (synthetic)', 'campus', 'campus_rbe', 'knew_on', today - 60, 'filed_on', today - 40, 'title', 'Fee for a lost library book (demo)',
    'summary', 'We were charged for a book we returned. The front desk has the slip we were given that day.', 'relief', 'Take the fee off our account.'), 'Website', 'sam.okoro@families.example');
  gid := (g ->> 'id')::uuid;
  update grievance_steps set heard_on = today - 32, present = 'The parent and the principal', notes = 'The parent showed the return slip. The library log has no entry for that day.', decision_due = today - 12 where grievance = gid;
  update grievance_steps set outcome = 'Partly granted', decision = 'The slip shows a return, but not which book. The fee is cut in half while the library looks for it. This rests on the slip and the library log.', relief = 'Half the fee is taken off now, and the rest if the book is found.', decided_on = today - 15, decided_by = maya where grievance = gid;
  update grievances set status = 'Decided', appeal_by = today + 5 where id = gid;
  perform _grievance_write(gid, 'Decided', 'Partly granted at the campus level.', true);
  g := _grievance_file(jsonb_build_object('filer_kind', 'Parent or guardian', 'name', 'Noor Haddad (synthetic)', 'campus', 'campus_fhs', 'knew_on', today - 100, 'filed_on', today - 80, 'title', 'Practice schedule on a religious holiday (demo)',
    'summary', 'Practice was required on a day our family keeps, after we gave notice in writing.', 'relief', 'A rule that practice on such a day is excused.', 'wants_open', 'Open'), 'Website', 'noor.haddad@families.example');
  gid := (g ->> 'id')::uuid;
  for x in select * from (values (1, 'Campus', 72, 60, 'Denied', 'The coach did not have the notice in time. This rests on the coach''s calendar and the email the family sent.'), (2, 'Superintendent', 34, 20, 'Partly granted', 'Practice on such a day is excused from now on. No change is made to the past.')) z(no, lv, held, dec, out_, words) loop
    if x.no = 2 then perform _grievance_write(gid, 'Appeal', 'The notice was sent three weeks before.', true, true); perform _grievance_open_level(gid, 'Superintendent', today - 44); end if;
    update grievance_steps set heard_on = today - x.held, present = 'The parent and the person hearing it', notes = 'Both sides spoke. The email was read out.' where grievance = gid and no = x.no;
    update grievance_steps set outcome = x.out_, decision = x.words, relief = case when x.no = 2 then 'Practice on a day of religious observance is excused with notice.' end, decided_on = today - x.dec, decided_by = hearer where grievance = gid and no = x.no;
  end loop;
  perform _grievance_write(gid, 'Appeal', 'We ask the Board to write it into policy.', true, true);
  perform _grievance_open_level(gid, 'Board', today - 20);
  update grievances set sample = true where org_id = t and filed_via <> 'Human Resource';

  -- ================ records
  insert into legal_role_holders (role, person_id, reference, assigned_by) values ('records_management_officer', sec, 'Board minutes, item 9 (demo)', supt) on conflict do nothing;
  if legal_value('records.schedule_gr.adopted') #>> '{}' is distinct from 'yes' then
    select coalesce(max(version), 0) + 1 into v from legal_config_versions;
    insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, proposed_at, decided_at)
      values (v, current_legal_baseline(), 'records.schedule_gr.adopted', 'approved', today - 60, 'The Board adopted this schedule (demo)', '{"additional_approvals": ["records_management_officer", "legal_counsel"]}', chief, now() - interval '63 days', now() - interval '60 days') returning id into r;
    insert into legal_config_values (version_id, setting_key, value, decision_reference, legal_review_status) values (r, 'records.schedule_gr.adopted', '"yes"', 'Board minutes, item 10 (demo)', 'approved');
    insert into legal_config_approvals (version_id, approver, role, decision, note) values (r, sec, 'records_management_officer', 'approve', '(demo)'), (r, counsel, 'legal_counsel', 'approve', '(demo)');
  end if;
  for x in select * from (values ('1', 'Work order slips, fall 2023, Riverbend Elementary (demo)', 'GR1075-19', 1130), ('2', 'Work order slips, spring 2024, Lakeview Middle (demo)', 'GR1075-19', 960), ('3', 'Memos on room assignments, 2023 (demo)', 'GR1000-26b', 1200),
      ('4', 'Report of storm damage to the gym roof, 2023 (demo)', 'GR1075-15', 1250), ('5', 'Work order slips, fall 2025, Founders High (demo)', 'GR1075-19', 400), ('6', 'Memos on the copier contract, 2023 (demo)', 'GR1000-26b', 1150)) z(k, title, series, age) loop
    insert into documents (id, title, kind, sha256, created_by, created_at) values (('b7000000-0000-4000-8000-0000000000e' || x.k)::uuid, x.title, 'file', encode(sha256(convert_to(x.title, 'UTF8')), 'hex'), spec, (today - x.age)::timestamptz + interval '15 hours');
    insert into record_classifications (table_name, record_id, series_number, trigger_dates, classified_by, classified_at) values ('documents', 'b7000000-0000-4000-8000-0000000000e' || x.k, x.series, jsonb_build_object('created', today - x.age), sec, now() - interval '30 days');
  end loop;

  -- a hold: the roof claim. Devon has read the notice; the teacher has not.
  select coalesce(max(hold_no), 0) + 1 into n from legal_holds;
  insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason, next_review_date, placed_by, date_initiated)
    values (n, 'Gym roof claim (demo)', 'insurance_claim', counsel, '{"series": ["GR1075-15"]}', 'The insurer has the claim for the storm damage to the gym roof. (demo)', today + 5, counsel, today - 85) returning id into h;
  insert into legal_hold_notices (hold_id, custodian, sent_at, acknowledged_at) values (h, spec, now() - interval '85 days', now() - interval '84 days'), (h, teacher, now() - interval '2 days', null);

  -- one request waiting: a records specialist asked, the head of the office signed, the records officer is next
  select coalesce(max(request_no), 0) + 1 into n from disposition_requests;
  insert into disposition_requests (request_no, category, confidentiality, reason, required_roles, requested_by, requested_at, department)
    values (n + 1, 'routine_administrative', 'confidential', 'Their time under the adopted schedule has passed. (demo)', _disposition_roles('routine_administrative'), isaac, now() - interval '3 days', 'public_information_office') returning id into r;
  insert into disposition_items (request_id, table_name, record_id, gates) values (r, 'documents', 'b7000000-0000-4000-8000-0000000000e6', '{"eligible": true}');
  insert into disposition_approvals (request_id, approver, role, note, at) values (r, pio, 'department_head', null, now() - interval '2 days');

  -- one carried out last month: nothing was really destroyed, and its record ids are made up
  insert into disposition_requests (request_no, category, confidentiality, reason, status, required_roles, requested_by, requested_at, approved_at, method, certificate_id, executed_by, executed_at, department)
    values (n, 'routine_administrative', 'confidential', 'Work order slips from the 2022 school year. (demo)', 'executed', _disposition_roles('routine_administrative'), isaac, now() - interval '40 days', now() - interval '36 days', 'vendor_certified_destruction', 'DC-' || n, isaac, now() - interval '35 days', 'public_information_office') returning id into r;
  insert into disposition_approvals (request_id, approver, role, at) values (r, pio, 'department_head', now() - interval '38 days'), (r, sec, 'records_management_officer', now() - interval '36 days');
  insert into disposition_log (request_id, table_name, record_id, series, retention, method, copies, approvals, certificate_id, executed_by, executed_at)
    values (r, 'documents', 'demo-2022-work-order-slips', '["GR1075-19"]', jsonb_build_object('GR1075-19', jsonb_build_object('state', 'expired', 'period', '2 years.', 'trigger', 'created', 'trigger_date', today - 1500, 'eligible_on', today - 770)), 'vendor_certified_destruction',
      '[{"system": "k12stack", "kind": "primary", "action": "vendor_certified_destruction"}, {"system": "nightly_backup", "kind": "backup"}]', jsonb_build_array(jsonb_build_object('by', pio, 'role', 'department_head'), jsonb_build_object('by', sec, 'role', 'records_management_officer')), 'DC-' || n, isaac, now() - interval '35 days') returning id into l;
  insert into disposition_copies (request_id, log_id, title, system, kind, action, ages_out_on) values (r, l, 'Work order slips, 2022 (demo)', 'Nightly backup', 'backup', 'ages out', today - 1);
  insert into disposition_copies (request_id, log_id, title, system, kind, action) values (r, l, 'Work order slips, 2022 (demo)', 'Paper, box 14 in the warehouse', 'primary', 'vendor_certified_destruction');
end $seed$;
