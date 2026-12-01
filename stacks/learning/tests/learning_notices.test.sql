-- fixture: none  (written against core/tests/seed.sql alone; moved from core/tests in work order task 5)
-- Teaching and Learning, phase 3 (0078): progress notices with parent signatures (TEC §28.022) and the
-- extracurricular eligibility watch (TEC §33.081).
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set SEC  '00000000-0000-0000-0000-000000000021'
\set OTHER '00000000-0000-0000-0000-000000000022'
\set TCH  '00000000-0000-0000-0000-000000000023'
\set TCH2 '00000000-0000-0000-0000-000000000024'
\set CNI  '00000000-0000-0000-0000-000000000025'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set GB   'e0000000-0000-0000-0000-000000000002'
\set GMA  'e0000000-0000-0000-0000-000000000003'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set BO   'f0000000-0000-0000-0000-000000000002'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

insert into auth.users (id) values (:'PRIN'), (:'SEC'), (:'OTHER'), (:'TCH'), (:'TCH2'), (:'CNI'), (:'GA'), (:'GB'), (:'GMA');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'pat@d.example'), (:'SEC', :'SEC', 'Sue Office', 'Administrative Assistant', 2, 'sue@d.example'),
  (:'OTHER', :'OTHER', 'Olu Other', 'Principal', 3, 'olu@d.example'), (:'TCH', :'TCH', 'Terry Teacher', 'Teacher', 2, 'terry@d.example'),
  (:'TCH2', :'TCH2', 'Tina Other', 'Teacher', 2, 'tina@d.example'), (:'CNI', :'CNI', 'Cam Curriculum', 'Director', 3, 'cam@d.example');
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary'), ('c0000000-0000-0000-0000-000000000002', 'location', 'LMS', 'Lakeview Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001'),
  ('campus_lms', 'Lakeview Middle', 'campus', 'supt', :'OTHER', 'c0000000-0000-0000-0000-000000000002');
insert into org_units (id, name, kind, reports_to) values ('curriculum_instruction', 'Curriculum and Instruction', 'department', 'supt') on conflict do nothing;
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'SEC', 'campus_rbe', 'Administrative Assistant', :'PRIN'), (:'OTHER', 'campus_lms', 'Principal', :'SUPT'),
  (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'), (:'TCH2', 'campus_rbe', 'Teacher', :'PRIN'), (:'CNI', 'curriculum_instruction', 'Director', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '13 years', '7', 'c0000000-0000-0000-0000-000000000001'),
  (:'BO', 'S-1002', 'Bo', 'Sample', current_date - interval '13 years', '7', 'c0000000-0000-0000-0000-000000000001');
insert into guardians (id, auth_user_id, full_name, email) values
  (:'GA', :'GA', 'Parent A', 'a@example.org'), (:'GB', :'GB', 'Parent B', 'b@example.org'), (:'GMA', :'GMA', 'Grandma', 'gma@example.org');
insert into student_guardians (student, guardian, relationship, identity_verified, is_primary) values
  (:'AVA', :'GA', 'parent', true, true), (:'BO', :'GB', 'parent', true, true);
insert into family_access_grants (student, guardian, scopes, granted_by) values (:'AVA', :'GMA', '{grades}', :'GA');
insert into academic_sessions (id, name, kind, starts_on, ends_on) values
  ('a5000000-0000-0000-0000-000000000001', '2026-27', 'school_year', current_date - 100, current_date + 150),
  ('a5000000-0000-0000-0000-000000000002', 'Six weeks 2', 'grading_period', current_date - 50, current_date - 1);

set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok(t_allowed(save_course('MATH7', 'Math, Grade 7', 'Mathematics', '{7}', null, true)), 'A foundation course is flagged (TEC §28.002(a)(1))');
select t_ok(t_allowed(save_course('ART7', 'Art, Grade 7', 'Fine arts', '{7}')), 'and a course that isn''t');
select t_ok(t_allowed(save_course('HMATH7', 'Honors Math, Grade 7', 'Mathematics', '{7}', null, true, true)), 'and a course the district identifies under TEC §33.081(d-1)');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select save_class('MATH7', 'RBE', '2026-27', '01', '1', 'terry@d.example') ->> 'id' as cls \gset
select save_class('ART7', 'RBE', '2026-27', '01', '2', 'terry@d.example') ->> 'id' as art \gset
select save_class('HMATH7', 'RBE', '2026-27', '01', '3', 'terry@d.example') ->> 'id' as hon \gset
select enroll_student(:'cls', 'S-1001'), enroll_student(:'cls', 'S-1002'), enroll_student(:'art', 'S-1001'), enroll_student(:'hon', 'S-1002');
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_assignment(:'cls', 'Practice', null, 'Daily work', 20, now() - interval '5 days', null, '{}', true) ->> 'id' as a1 \gset
select save_assignment(:'cls', 'Paper quiz', null, 'Assessments', 50, now() - interval '3 days', null, '{}', true, null, null, 'in_class') ->> 'id' as a2 \gset
select save_assignment(:'hon', 'Hard set', null, 'Daily work', 20, now() - interval '5 days', null, '{}', true) ->> 'id' as h1 \gset
select grade_work(:'a1', :'AVA', 10), grade_work(:'a1', :'BO', 18), grade_work(:'h1', :'BO', 8);

-- ===== Drafting three-week notices =====
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(draft_progress_notices(:'cls')), 'Only the class''s teacher drafts its notices');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(draft_progress_notices(:'art')), 'Three-week notices are only for foundation subjects');
select t_ok((select string_agg(n ->> 'student', ',') from jsonb_array_elements(my_progress_notices() -> 'needed') n where n ->> 'class' = :'cls') = 'Sample, Ava',
  'In math, Terry sees that Ava (50%) needs a notice; Bo''s ungraded paper quiz doesn''t count against him');
select t_ok(exists (select 1 from jsonb_array_elements(my_progress_notices() -> 'needed') n where n ->> 'class' = :'hon'),
  'Notices still apply in an honors foundation course (only eligibility treats (d-1) courses differently)');
select t_ok((draft_progress_notices(:'cls') ->> 'drafted')::int = 1, 'Terry drafts it');
select t_ok((draft_progress_notices(:'cls') ->> 'drafted')::int = 0, 'Drafting again doesn''t duplicate it');
select id as n1 from progress_notices where student = :'AVA' \gset
reset role;
select t_ok((select status from progress_notices where id = :'n1') = 'draft' and (select average from progress_notices where id = :'n1') = 50.0
        and (select snapshot ->> 'basis' from progress_notices where id = :'n1') like 'TEC §28.022(a)(3)%', 'The draft carries the average and its legal basis');
select t_ok(not exists (select 1 from email_outbox where kind = 'progress_notice'), 'Nothing goes out until the teacher sends it');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(update_progress_notice(:'n1', 'x')), 'Another teacher can''t edit it');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(update_progress_notice(:'n1', 'Ava can redo the practice set by Friday.')), 'Terry adds a comment');
select t_ok((send_progress_notices(array[:'n1']::uuid[]) ->> 'sent')::int = 1, 'and sends it');
select t_ok(not t_allowed(update_progress_notice(:'n1', 'changed')), 'A sent notice can''t be changed');
reset role;
select t_ok(exists (select 1 from email_outbox where kind = 'progress_notice' and to_email = 'a@example.org' and body like '%TEC §28.022%'),
  'Parent A is emailed, with the law behind the notice');
select t_ok(not exists (select 1 from email_outbox where kind = 'progress_notice' and to_email = 'gma@example.org'), 'An invited family member isn''t sent the notice');

-- ===== The parent signs =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'GMA', false);
select t_ok(not t_allowed(family_notices(:'AVA')), 'Grandma doesn''t receive notices');
select t_ok(not t_allowed(acknowledge_progress_notice(:'n1', 'Grandma')), 'and can''t sign them');
select set_config('request.jwt.claim.sub', :'GB', false);
select t_ok(not t_allowed(acknowledge_progress_notice(:'n1', 'Parent B')), 'Another student''s parent can''t sign it');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(jsonb_array_length(family_notices(:'AVA') -> 'notices') = 1, 'Parent A sees the notice in the family portal');
select t_ok(not t_allowed(acknowledge_progress_notice(:'n1', '  ')), 'Signing needs a typed name');
reset role;
update settings set value = 'false' where key = 'lms_notice_esign';
set role authenticated;
select t_ok(not t_allowed(acknowledge_progress_notice(:'n1', 'Parent A')), 'A district that takes only paper signatures refuses electronic ones');
reset role;
update settings set value = 'true' where key = 'lms_notice_esign';
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'GA', 'email', 'a@example.org')::text, false);
select t_ok(t_allowed(acknowledge_progress_notice(:'n1', 'Parent A', 'We will work on it.', true, '{"agent": "test"}')), 'Parent A signs electronically and asks for a conference');
select t_ok(not t_allowed(acknowledge_progress_notice(:'n1', 'Parent A')), 'A notice is signed once');
select set_config('request.jwt.claims', '', false);
reset role;
select t_ok((select ack_record ->> 'typed_name' = 'Parent A' and ack_record ->> 'email' = 'a@example.org' and length(ack_record ->> 'notice_hash') = 64
               and ack_method = 'electronic' and conference_requested from progress_notices where id = :'n1'),
  'The record verifies the acknowledgment: who, when, the typed name and what was signed (TEC §28.022(e))');
select t_ok(exists (select 1 from disclosure_log where student = :'AVA' and area = 'notices'), 'Viewing and signing are logged');

-- ===== 12-week notices and paper signatures =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(draft_twelve_week_notices('RBE')), 'The campus office drafts the 12-week notices, not teachers');
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok(not t_allowed(draft_twelve_week_notices('RBE')), 'and only for its own campus');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok((draft_twelve_week_notices('RBE') ->> 'drafted')::int = 2, 'The office drafts one per student, covering every class (TEC §28.022(a)(2))');
select id as n2 from progress_notices where kind = 'twelve_week' and student = :'BO' \gset
select id as n3 from progress_notices where kind = 'twelve_week' and student = :'AVA' \gset
reset role;
select t_ok((select jsonb_array_length(snapshot -> 'classes') from progress_notices where id = :'n2') = 2, 'Bo''s lists both his classes');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SEC', false);
select send_progress_notices(array[:'n2', :'n3']::uuid[]);
select t_ok(not t_allowed(record_handwritten_notice(:'n2', '')), 'A paper signature records who signed');
select t_ok(t_allowed(record_handwritten_notice(:'n2', 'Parent B', repeat('c', 64))), 'The office records Bo''s paper notice, with the scanned page');
reset role;
select t_ok((select ack_method = 'handwritten' and ack_received_by = :'SEC' from progress_notices where id = :'n2'), 'It is marked handwritten, received by the office');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(exempt_progress_notice(:'n3', 'married')), 'Teachers don''t decide exemptions');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok(not t_allowed(exempt_progress_notice(:'n3', 'is_18')), 'Exemptions are only those in TEC §28.022(c)');
select t_ok(not t_allowed(exempt_progress_notice(:'n2', 'married')), 'A signed notice can''t be made exempt');

-- ===== Overdue signatures and the tracker =====
reset role;
update progress_notices set sent_at = now() - interval '8 days' where id = :'n3';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select notice_tracker() as tr \gset
select t_ok((select (t ->> 'signed')::int from jsonb_array_elements(:'tr'::jsonb -> 'teachers') t where t ->> 'teacher' = 'Terry Teacher') = 1,
  'The principal sees Terry''s signed notice');
select t_ok((select bool_or((x ->> 'overdue')::boolean) from jsonb_array_elements(:'tr'::jsonb -> 'twelve_week') x), 'and the 12-week notice overdue for a signature');
select t_ok((select jsonb_array_length(t -> 'items') = (t ->> 'draft')::int + (t ->> 'sent')::int + (t ->> 'signed')::int
               from jsonb_array_elements(:'tr'::jsonb -> 'teachers') t where t ->> 'teacher' = 'Terry Teacher'), 'Every count opens the notices behind it');
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok((select count(*) from progress_notices) = 0 and jsonb_array_length(notice_tracker() -> 'teachers') = 0, 'Another campus sees none of it');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from progress_notices) = 0, 'The System Architect reads no notices');

-- ===== Eligibility (TEC §33.081) =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(eligibility_watch()), 'Teachers don''t run the eligibility review');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select eligibility_watch('a5000000-0000-0000-0000-000000000002') as ew \gset
select t_ok((select count(*) from jsonb_array_elements(:'ew'::jsonb -> 'students') s where s ->> 'name' = 'Sample, Ava') = 1, 'Ava, below 70 in math, is on the watch');
select t_ok((select count(*) from jsonb_array_elements(:'ew'::jsonb -> 'students') s where s ->> 'name' = 'Sample, Bo') = 0,
  'Bo, below 70 only in a course identified under (d-1), is not');
select t_ok((:'ew'::jsonb -> 'period' ->> 'ended')::boolean, 'Six weeks 2 has ended, so it is ready for review');
reset role;
insert into academic_sessions (id, name, kind, starts_on, ends_on) values ('a5000000-0000-0000-0000-000000000003', 'Six weeks 3', 'grading_period', current_date, current_date + 40);
set role authenticated;
select t_ok(not t_allowed(decide_eligibility(:'AVA', 'a5000000-0000-0000-0000-000000000003', 'ineligible', 'x')), 'Eligibility isn''t decided before the period ends');
select t_ok(not t_allowed(decide_eligibility(:'AVA', 'a5000000-0000-0000-0000-000000000002', 'ineligible', '')), 'A decision records its basis');
select t_ok(t_allowed(decide_eligibility(:'AVA', 'a5000000-0000-0000-0000-000000000002', 'ineligible', 'Math average 50 at the end of Six weeks 2. Practice allowed.')),
  'The principal decides');
select t_ok((select s -> 'decision' ->> 'status' from jsonb_array_elements(eligibility_watch('a5000000-0000-0000-0000-000000000002') -> 'students') s where s ->> 'name' = 'Sample, Ava') = 'ineligible',
  'The decision shows on the watch');
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok(not t_allowed(decide_eligibility(:'AVA', 'a5000000-0000-0000-0000-000000000002', 'eligible', 'x')), 'Another campus''s principal can''t decide for Ava');
reset role;
select t_ok(exists (select 1 from events where name = 'learning.eligibility.decided'), 'The decision is announced to other stacks');
