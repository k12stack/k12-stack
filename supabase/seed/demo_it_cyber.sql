-- Demo district data (synthetic). Load after supabase/seed/demo.sql; never run in a real district.
-- Applied to the dev project on 2026-11-28 as migration 20261128205514_it_cyber_demo_seed.

do $$
declare o uuid := 'a0000000-0000-0000-0000-000000000001'; coord uuid := 'd0000000-0000-0000-0000-000000000014';
begin
  perform set_config('k12.org', o::text, true);
  if exists (select 1 from cyber_evidence where org_id = o) then return; end if;   -- once only
  perform _cy_seed_catalog(o);
  update cyber_settings set coordinator = coord, coordinator_designated_on = date '2024-08-01', staff_target_pct = 95, staff_frequency_months = 12, erate = true where org_id = o;

  insert into cyber_evidence (org_id, requirement, title, effective_on, recorded_by)
  select o, r.id, v.title, v.d::date, coord from (values
    ('G2','Board policy CQB(LOCAL) adopted','2025-09-15'),
    ('G3','Policy mapped to the 42 Texas Cybersecurity Framework objectives','2025-09-15'),
    ('G4','Texas Cybersecurity Framework self-assessment','2024-03-10'),
    ('T5','Annual training certification submitted to the state','2026-08-22'),
    ('I6','Incident response plan reviewed by cabinet','2026-02-10'),
    ('P1','Covered applications policy (state model) adopted','2023-10-12'),
    ('S3','Device transfer rules adopted, including the internet filter','2024-07-15'),
    ('S4','FERPA notice published in the 2026–27 student handbook','2026-08-05'),
    ('C1','Internet safety policy CQ(LOCAL) adopted at a noticed board meeting','2023-06-19'),
    ('C3','Digital citizenship lessons delivered, grades K–12','2026-09-30')
  ) v(code, title, d) join cyber_requirements r on r.org_id = o and r.code = v.code;

  insert into cyber_training (org_id, person, name, group_kind, course_kind, program, completed_on) values
    (o, coord, 'Demo IT Director', 'Coordinator', 'Cybersecurity', 'Texas Cybersecurity Awareness Training (state certified)', '2025-10-02'),
    (o, coord, 'Demo IT Director', 'Coordinator', 'Cybersecurity', 'Texas Cybersecurity Awareness Training (state certified)', '2026-09-18'),
    (o, coord, 'Demo IT Director', 'Coordinator', 'AI', 'Texas AI Awareness Training (state certified)', '2026-03-02');
  insert into cyber_training (org_id, name, group_kind, course_kind, program, completed_on)
  select o, t.name, 'Trustee', 'Cybersecurity', 'Texas Cybersecurity Awareness Training (state certified)', x.d::date
  from (values ('Trustee, Place 1: Maria Alvarez','2026-04-08','2026-09-22'), ('Trustee, Place 2: James Whitfield','2026-04-08','2026-10-06'),
               ('Trustee, Place 3: Priya Raman','2026-03-30','2026-09-22'), ('Trustee, Place 4: Robert Okafor','2026-05-11',null),
               ('Trustee, Place 5: Linda Castillo','2026-04-21','2026-10-20'), ('Trustee, Place 6: Daniel Brooks','2026-06-02',null),
               ('Trustee, Place 7: Grace Nguyen','2026-04-08','2026-11-03')) t(name, a, b)
  cross join lateral (values (t.a), (t.b)) x(d) where x.d is not null;

  insert into cyber_staff_training (org_id, as_of, required, completed, source) values
    (o, '2026-08-20', 6790, 6655, 'the district training system'), (o, '2026-11-20', 6840, 6012, 'the district training system');

  insert into cyber_incidents (org_id, ref, title, kind, summary, detected_at, student_data, texans_affected, txcc_reported_at, tea_reported_at, recovered_at, txcc_final_at, parents_notified_at, ag_notified_at, individuals_notified_at, closed_at, logged_by) values
    (o, 'CI-2025-03', 'Ransomware blocked on a campus file server', 'Ransomware', 'Endpoint protection stopped encryption on one server; restored from backup the next day. No data left the network.',
       '2025-12-02 15:40+00', false, 0, '2025-12-02 21:05+00', null, '2025-12-03 23:00+00', '2025-12-10 18:00+00', null, null, null, '2025-12-12 16:00+00', coord),
    (o, 'CI-2026-02', 'Reading app vendor breach', 'Vendor breach', 'The vendor reported unauthorized access to its hosted database, including student names, grades and reading levels.',
       '2026-05-06 15:00+00', true, 1420, '2026-05-09 13:00+00', '2026-05-09 13:00+00', '2026-05-20 20:00+00', '2026-06-01 17:00+00', '2026-05-14 22:00+00', '2026-05-28 16:00+00', '2026-05-14 22:00+00', '2026-06-05 16:00+00', coord),
    (o, 'CI-2026-04', 'Staff mailbox takeover from a phishing email', 'Phishing or account takeover', 'A counselor''s account was taken over and used to forward 38 student records before MFA was enforced on the account.',
       '2026-10-27 14:10+00', true, 38, '2026-10-28 20:30+00', '2026-10-28 20:30+00', '2026-11-13 21:00+00', null, '2026-11-04 18:00+00', null, '2026-11-04 18:00+00', null, coord);

  insert into cyber_apps (org_id, name, vendor, used_by, student_data, dpa_signed_on, dpa_expires_on, consent_required, consent_on_file, status) values
    (o, 'Reading Quest', 'Bright Path Learning', 'Students', true, '2024-08-12', '2027-08-12', true, true, 'Approved'),
    (o, 'MathSprint', 'Numera Inc.', 'Students', true, '2023-10-01', '2026-10-01', true, true, 'Approved'),
    (o, 'Quizzly', 'Quizzly LLC', 'Students and staff', true, null, null, true, true, 'Approved'),
    (o, 'Mood Check-In', 'Wellspring EdTech', 'Students', true, '2025-01-10', '2028-01-10', true, false, 'Approved'),
    (o, 'Learning Hub (LMS)', 'Course Systems Co.', 'Students and staff', true, '2024-07-01', '2027-06-30', false, false, 'Approved'),
    (o, 'Science Lab Sim', 'Labwise', 'Students', true, '2025-08-20', '2027-01-10', true, true, 'Approved'),
    (o, 'KeyQuest Typing', 'KeyQuest', 'Students', true, '2025-02-14', '2028-02-14', true, true, 'Approved'),
    (o, 'Video Studio', 'Framecraft', 'Students and staff', true, '2025-09-02', '2027-09-02', true, true, 'Approved'),
    (o, 'Library Catalog', 'Shelfworks', 'Students and staff', true, '2024-01-15', '2028-01-15', false, false, 'Approved'),
    (o, 'Parent Messaging', 'SchoolTalk', 'Students and staff', true, '2024-06-03', '2027-06-03', false, false, 'Approved'),
    (o, 'Staff Time Clock', 'ClockRight', 'Staff', false, null, null, false, false, 'Approved'),
    (o, 'AI Writing Coach', 'Scribe Labs', 'Students', true, null, null, true, false, 'Pending review');

  insert into cyber_prohibited (org_id, app, device_count, found_on, cleared_on, note) values
    (o, 'TikTok', 3, '2026-11-18', null, 'District-issued staff phones, Athletics department'),
    (o, 'WeChat', 1, '2026-09-03', '2026-09-04', 'Removed by device management');

  insert into cyber_metrics (org_id, key, value, text_value, as_of, source) values
    (o, 'mfa_pct', 96.4, null, '2026-11-21', 'email admin console'),
    (o, 'edr_pct', 91, null, '2026-11-21', 'TEA-funded EDR console'),
    (o, 'local_admin_pct', 97, null, '2026-11-21', 'device management'),
    (o, 'filter_coverage_pct', 100, null, '2026-11-21', 'web filter console'),
    (o, 'dmarc_policy', null, 'quarantine', '2026-11-21', 'DNS'),
    (o, 'restore_test_on', null, 'Student information system restored to a test server', '2026-07-02', 'backup console'),
    (o, 'offline_backup', null, 'yes, immutable cloud copy', '2026-07-02', 'backup console'),
    (o, 'kev_overdue', 2, null, '2026-11-22', 'vulnerability scanner');
end $$;
