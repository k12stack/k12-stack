-- fixture: none  (written against core/tests/seed.sql alone; moved from core/tests in work order task 5)
-- Teaching and Learning, phase 4 (0079): the curriculum library (Personal, Campus Shared, District Approved) with forks,
-- lineage and sealed approvals; HB 1605: TEC §21.4045 supplemental agreements, §26.006 parent access,
-- §26.0061 review requests, §31.154(c) teacher-developed materials, §31.1011 TEKS coverage.
\set SUPT '00000000-0000-0000-0000-000000000002'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set OTHER '00000000-0000-0000-0000-000000000022'
\set TCH  '00000000-0000-0000-0000-000000000023'
\set TCH2 '00000000-0000-0000-0000-000000000024'
\set CNI  '00000000-0000-0000-0000-000000000025'
\set ADIR '00000000-0000-0000-0000-000000000026'
\set TLMS '00000000-0000-0000-0000-000000000027'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set GMA  'e0000000-0000-0000-0000-000000000003'
\set AVA  'f0000000-0000-0000-0000-000000000001'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

insert into auth.users (id) values (:'PRIN'), (:'OTHER'), (:'TCH'), (:'TCH2'), (:'CNI'), (:'ADIR'), (:'TLMS'), (:'GA'), (:'GMA');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'pat@d.example'), (:'OTHER', :'OTHER', 'Olu Other', 'Principal', 3, 'olu@d.example'),
  (:'TCH', :'TCH', 'Terry Teacher', 'Teacher', 2, 'terry@d.example'), (:'TCH2', :'TCH2', 'Tina Other', 'Teacher', 2, 'tina@d.example'),
  (:'CNI', :'CNI', 'Cam Curriculum', 'Director', 3, 'cam@d.example'), (:'ADIR', :'ADIR', 'Ash Assistant', 'Assistant Director', 3, 'ash@d.example'),
  (:'TLMS', :'TLMS', 'Lee Lakeview', 'Teacher', 2, 'lee@d.example');
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary'), ('c0000000-0000-0000-0000-000000000002', 'location', 'LMS', 'Lakeview Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001'),
  ('campus_lms', 'Lakeview Middle', 'campus', 'supt', :'OTHER', 'c0000000-0000-0000-0000-000000000002');
insert into org_units (id, name, kind, reports_to) values ('curriculum_instruction', 'Curriculum and Instruction', 'department', 'supt') on conflict do nothing;
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'OTHER', 'campus_lms', 'Principal', :'SUPT'),
  (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'), (:'TCH2', 'campus_rbe', 'Teacher', :'PRIN'), (:'TLMS', 'campus_lms', 'Teacher', :'OTHER'),
  (:'CNI', 'curriculum_instruction', 'Director', :'SUPT'), (:'ADIR', 'curriculum_instruction', 'Assistant Director', :'CNI');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '13 years', '7', 'c0000000-0000-0000-0000-000000000001');
insert into guardians (id, auth_user_id, full_name, email) values (:'GA', :'GA', 'Parent A', 'a@example.org'), (:'GMA', :'GMA', 'Grandma', 'gma@example.org');
insert into student_guardians (student, guardian, relationship, identity_verified, is_primary) values (:'AVA', :'GA', 'parent', true, true);
insert into family_access_grants (student, guardian, scopes, granted_by) values (:'AVA', :'GMA', '{grades}', :'GA');
insert into academic_sessions (id, name, kind, starts_on, ends_on) values
  ('a5000000-0000-0000-0000-000000000001', '2026-27', 'school_year', current_date - 100, current_date + 150);
insert into standards (framework, code, statement, subject, grade) values
  ('TEKS', '7.4(A)', 'Represent constant rates of change (test text)', 'Mathematics', '7'),
  ('TEKS', '7.4(D)', 'Solve problems involving ratios and rates (test text)', 'Mathematics', '7'),
  ('TEKS', '7.10(A)', 'Write one-variable equations (test text)', 'Mathematics', '7');

set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select save_course('MATH7', 'Math, Grade 7', 'Mathematics', '{7}', null, true), save_course('ART7', 'Art, Grade 7', 'Fine arts', '{7}');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select save_class('MATH7', 'RBE', '2026-27', '01', '1', 'terry@d.example') ->> 'id' as cls \gset
select enroll_student(:'cls', 'S-1001');

-- ===== Personal =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_curriculum_item(null, 'Rates warm-up', 'lesson', 'MATH7', null, null, 'Ten minutes on unit rates.', 'Steps...', '[{"label":"Slides","url":"https://drive.example/rates"}]',
  array['7.4(A)']) ->> 'id' as mine \gset
select t_ok(:'mine' is not null, 'A teacher saves a lesson to their personal library');
select t_ok(not t_allowed(save_curriculum_item(null, 'Bad link', 'lesson', null, null, null, null, null, '[{"url":"http://x.example"}]')), 'Links must be https');
reset role;
select t_ok((select tier from curriculum_items where id = :'mine') = 'personal' and not (select parent_visible from curriculum_items where id = :'mine'),
  'Personal materials start private, not shown to parents (TEC §31.154(c))');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(curriculum_item(:'mine')) and not exists (select 1 from curriculum_items where id = :'mine'), 'Another teacher can''t see a personal item');
select t_ok(not t_allowed(save_curriculum_item(:'mine', 'Taken over')), 'or edit it');

-- ===== Campus Shared =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(submit_curriculum_item(:'mine', 'campus')), 'Terry submits it to Campus Shared');
select t_ok(not t_allowed(save_curriculum_item(:'mine', 'Changed while pending')), 'A pending item is sealed');
select t_ok(not t_allowed(decide_curriculum_item(:'mine', 'approve')), 'No one approves their own work');
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(decide_curriculum_item(:'mine', 'approve')), 'A teacher can''t approve');
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok(not t_allowed(decide_curriculum_item(:'mine', 'approve')), 'Another campus''s principal can''t approve');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(jsonb_array_length(curriculum_library() -> 'to_approve') = 1, 'Pat sees it waiting');
select t_ok(not t_allowed(decide_curriculum_item(:'mine', 'return', '')), 'Returning it needs a note for the author');
select decide_curriculum_item(:'mine', 'approve', 'Good warm-up') as dec \gset
select t_ok(t_allowed(:'dec'::jsonb) and length(:'dec'::jsonb ->> 'sealed') = 64, 'Pat approves it, sealing a hash of the content');
reset role;
select t_ok((select tier from curriculum_items where id = :'mine') = 'campus' and (select parent_visible from curriculum_items where id = :'mine')
        and (select approved_sha256 = _item_sha(i) from curriculum_items i where id = :'mine'), 'It is Campus Shared, and the seal matches');
select t_ok(exists (select 1 from events where name = 'learning.material.approved'), 'The approval is announced');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(t_allowed(curriculum_item(:'mine')), 'Teachers at the campus see it');
select t_ok(not t_allowed(save_curriculum_item(:'mine', 'x')), 'Shared items are sealed for everyone');
select set_config('request.jwt.claim.sub', :'TLMS', false);
select t_ok(not t_allowed(curriculum_item(:'mine')), 'A teacher at another campus doesn''t');

-- ===== Forks and lineage =====
select set_config('request.jwt.claim.sub', :'TCH2', false);
select fork_curriculum_item(:'mine') ->> 'id' as fork \gset
select t_ok(t_allowed(save_curriculum_item(:'fork', 'Rates warm-up (Tina''s)')), 'Tina forks it and edits her copy');
select fork_curriculum_item(:'fork') ->> 'id' as fork2 \gset
select t_ok((curriculum_item(:'fork2') -> 'lineage' -> 0 ->> 'id') = :'fork' and (curriculum_item(:'fork2') -> 'lineage' -> 1 ->> 'id') = :'mine',
  'A fork of a fork traces back to the original');
reset role;
select t_ok((select root from curriculum_items where id = :'fork2') = :'mine', 'and keeps the root');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok((curriculum_item(:'mine') ->> 'forks_total')::int = 1, 'The original counts its forks');

-- ===== District Approved =====
select t_ok(t_allowed(submit_curriculum_item(:'mine', 'district')), 'Terry submits the campus item for District Approved');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(decide_curriculum_item(:'mine', 'approve')), 'A principal can''t approve for the district');
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok(t_allowed(decide_curriculum_item(:'mine', 'return', 'Tag 7.4(D) too.')), 'Curriculum and Instruction returns it with a note');
reset role;
select t_ok((select tier || '/' || status from curriculum_items where id = :'mine') = 'campus/active', 'It stays Campus Shared');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select save_curriculum_item(null, 'Unit 3: Proportional relationships', 'unit', 'MATH7', null, null, 'Ratios and rates', null, null,
  array['7.4(A)', '7.4(D)'], 'adopted', true, 3) ->> 'id' as unit \gset
select t_ok(t_allowed(submit_curriculum_item(:'unit', 'district')), 'Cam submits an adopted unit');
select t_ok(not t_allowed(decide_curriculum_item(:'unit', 'approve')), 'and can''t approve it himself');
select set_config('request.jwt.claim.sub', :'ADIR', false);
select t_ok(t_allowed(decide_curriculum_item(:'unit', 'approve')), 'Another approver in Curriculum and Instruction does');
select save_curriculum_item(null, 'Unit 3 quiz', 'assessment', 'MATH7', null, null, 'Quiz', null, null, array['7.4(A)']) ->> 'id' as quiz \gset
select submit_curriculum_item(:'quiz', 'district');
select set_config('request.jwt.claim.sub', :'CNI', false);
select decide_curriculum_item(:'quiz', 'approve');
select set_config('request.jwt.claim.sub', :'TLMS', false);
select t_ok(t_allowed(curriculum_item(:'unit')), 'District Approved materials are open to teachers at every campus');
select t_ok(jsonb_array_length(curriculum_library('proportional') -> 'items') = 1, 'Search finds it by title');
select t_ok(jsonb_array_length(curriculum_library('7.4(d)') -> 'items') = 1, 'and by TEKS code');

-- Using it in class
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(use_curriculum_item(:'unit', :'cls')), 'Only the class''s teacher uses it in the class');
select set_config('request.jwt.claim.sub', :'TCH', false);
select use_curriculum_item(:'unit', :'cls') ->> 'assignment' as asg \gset
reset role;
select t_ok((select status from assignments where id = :'asg') = 'draft' and (select source_item from assignments where id = :'asg') = :'unit',
  'Using it creates a draft assignment linked to its source');

-- ===== §31.1011 coverage and certification =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select materials_coverage() as cov \gset
select t_ok((select (c ->> 'standards')::int = 3 and (c ->> 'covered')::int = 2 and c -> 'missing' -> 0 ->> 'code' = '7.10(A)'
        from jsonb_array_elements(:'cov'::jsonb -> 'courses') c where c ->> 'course' = 'MATH7'), 'Coverage shows 2 of 3 TEKS covered and names the gap');
select t_ok(not t_allowed(record_materials_certification('Mathematics', '6-8', null)), 'A certification says whether every TEKS is covered');
select t_ok(t_allowed(record_materials_certification('Mathematics', '6-8', false, current_date, null, 'Gap in 7.10(A); supplement on order.')), 'Cam records the certification');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(materials_coverage()), 'Teachers don''t manage certification');

-- ===== §21.4045 =====
select set_config('request.jwt.claim.sub', :'CNI', false);
select request_material_development('terry@d.example', 'Unit 4 lessons', 'MATH7') as dr \gset
select t_ok(not t_allowed(:'dr'::jsonb) and :'dr'::jsonb ->> 'reason' like '%TEC §21.4045(b)%',
  'Asking a foundation teacher to create materials without a signed agreement is refused (TEC §21.4045(b))');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'learning.development.request' and outcome = 'Denied'), 'The refusal is logged');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok(t_allowed(request_material_development('terry@d.example', 'Art gallery walk', 'ART7')), 'A non-foundation request is allowed');
select t_ok(not t_allowed(offer_supplemental_agreement('cam@d.example', '{material_selection}', 'x', current_date, current_date + 30)), 'No one offers themselves an agreement');
select t_ok(not t_allowed(offer_supplemental_agreement('terry@d.example', '{grading}', 'x', current_date, current_date + 30)), 'Agreements cover lesson design or material selection');
select offer_supplemental_agreement('terry@d.example', '{initial_lesson_design}', 'Write Unit 4 lessons over the summer', current_date, current_date + 60,
  '{MATH7}', null, '$30 per hour, up to 20 hours') ->> 'id' as agr \gset
select t_ok(not t_allowed(request_material_development('terry@d.example', 'Unit 4 lessons', 'MATH7')), 'An offered agreement isn''t enough until Terry signs');
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(respond_supplemental_agreement(:'agr', true, 'Tina')), 'Only the teacher signs their agreement');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(respond_supplemental_agreement(:'agr', true, '')), 'Signing needs a typed name');
select t_ok(t_allowed(respond_supplemental_agreement(:'agr', true, 'Terry Teacher')), 'Terry signs');
select set_config('request.jwt.claim.sub', :'CNI', false);
select request_material_development('terry@d.example', 'Unit 4 lessons', 'MATH7') as dr2 \gset
select t_ok(t_allowed(:'dr2'::jsonb) and :'dr2'::jsonb ->> 'agreement' = :'agr', 'With a signed agreement the request goes through, tied to it');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(finish_development_request((:'dr2'::jsonb ->> 'id')::uuid, :'fork2')) is false, 'A request is completed only with the teacher''s own item');
select t_ok(t_allowed(finish_development_request((:'dr2'::jsonb ->> 'id')::uuid, null)), 'Terry marks it done');

-- ===== §26.006 parent access =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_curriculum_item(null, 'Terry''s own notes', 'lesson', 'MATH7') ->> 'id' as notes \gset
select save_curriculum_item(null, 'Terry''s shared practice', 'activity', 'MATH7', null, null, null, null, null, null, null, null, 5, true) ->> 'id' as shared \gset
select set_config('request.jwt.claim.sub', :'GA', false);
select family_materials(:'AVA') as fm \gset
select t_ok((:'fm'::jsonb ->> 'open')::boolean, 'Materials are open to parents during the school year (TEC §26.006(b))');
select t_ok((select string_agg(m ->> 'title', '|' order by m ->> 'title') from jsonb_array_elements(:'fm'::jsonb -> 'classes' -> 0 -> 'materials') m)
        = 'Rates warm-up|Terry''s shared practice|Unit 3: Proportional relationships',
  'Parents see District Approved and Campus Shared materials and what the teacher chose to share, never tests or private notes');
select t_ok(jsonb_array_length(family_materials(:'AVA', 'proportional') -> 'classes' -> 0 -> 'materials') = 1, 'and can search them by keyword');
select set_config('request.jwt.claim.sub', :'GMA', false);
select t_ok(not t_allowed(family_materials(:'AVA')), 'An invited family member isn''t the parent and doesn''t get §26.006 access');

-- ===== §26.0061 review requests =====
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(not t_allowed(request_material_review(:'AVA', 'Science', 'x')), 'A parent requests a review only for a subject the student takes');
select request_material_review(:'AVA', 'Mathematics', 'I''d like the rate lessons reviewed.') as rr \gset
select t_ok(t_allowed(:'rr'::jsonb) and not (:'rr'::jsonb ->> 'reviewed_this_year')::boolean, 'One parent can ask (TEC §26.0061(b))');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(material_reviews()), 'Teachers don''t see review requests');
select set_config('request.jwt.claim.sub', :'CNI', false);
select id as rq from material_review_requests where request_no = (:'rr'::jsonb ->> 'request_no')::int \gset
select t_ok(not t_allowed(decide_material_review(:'rq', 'granted', current_date, '')), 'The board''s decision is recorded with its reason');
select t_ok(t_allowed(decide_material_review(:'rq', 'granted', current_date, 'Granted by the board.')), 'Cam records the board granting it');
select t_ok(not t_allowed(complete_material_review(:'rq', '', 'x')), 'A completed review names the reviewer (TEC §31.0252(d))');
select t_ok(t_allowed(complete_material_review(:'rq', 'Region 4 ESC', 'Materials correspond to the adopted materials and TEKS rigor.')), 'and its result');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok((request_material_review(:'AVA', 'Mathematics') ->> 'reviewed_this_year')::boolean,
  'A second request the same year shows a review was already done (TEC §26.0061(d))');
select t_ok((family_materials(:'AVA') -> 'my_requests' -> -1 ->> 'status') = 'completed', 'The parent sees the outcome of their request');
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok((record_review_petition('LMS', 'Mathematics', '7', 30) ->> 'status') = 'granted', 'A petition from 25 percent or more requires a review');
select t_ok(not t_allowed(record_review_petition('LMS', 'Mathematics', '7', 60, true, current_date)), 'A petition from half or more can''t be denied');
select t_ok(not t_allowed(record_review_petition('LMS', 'Science', '7', 30, true)), 'A denial records the board meeting');
select t_ok((record_review_petition('LMS', 'Science', '7', 30, true, current_date) ->> 'status') = 'denied', 'The board may deny one from fewer than half by majority vote');
select t_ok((record_review_petition('LMS', 'Art', '7', 10) ->> 'status') = 'received', 'Under 25 percent, the board decides');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(decide_material_review(:'rq', 'denied', current_date, 'x')), 'Only Curriculum and Instruction records board decisions');

-- ===== The record holds =====
reset role;
select t_ok((select count(*) from curriculum_reviews where item = :'mine') >= 5, 'Every step is in the item''s history');
do $$ begin
  begin update curriculum_reviews set note = 'edited'; raise exception 'history changed'; exception when insufficient_privilege then null; end;
end $$;
select t_ok(true, 'The library''s history can''t be changed');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
do $$ begin
  begin insert into curriculum_items (title, owner) values ('direct', current_person_id()); raise exception 'direct insert allowed';
  exception when insufficient_privilege then null; end;
end $$;
select t_ok(true, 'Writes go only through the server functions');
reset role;

-- ===== Matching TEA's TEKS to courses (0081) =====
insert into standards (framework, code, statement, subject, grade, course_title) values
  ('TEKS', '112.42.c.1.A', 'Biology expectation (test text)', 'Science', '9', 'Biology'),
  ('TEKS', '112.43.c.1.A', 'Chemistry expectation (test text)', 'Science', '10', 'Chemistry'),
  ('TEKS', '111.28.b.3.A', 'Grade 7 math expectation (test text)', 'Mathematics', '7', 'Grade 7');
insert into courses (code, title, subject, grade_levels) values ('BIO', 'Biology', 'Science', '{9,10}');
select t_ok((select string_agg(code, ',' order by code) from _course_standards((select id from courses where code = 'BIO'))) = '112.42.c.1.A',
  'A high school course gets its own TEKS by course title, not every course that shares its grades');
select t_ok(exists (select 1 from _course_standards((select id from courses where code = 'MATH7')) where code = '111.28.b.3.A'),
  'A grade-level course still gets its grade''s TEKS');

-- ===== A material off the list, and an agreement ended early (0785) =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TLMS', false);
select t_ok(not (curriculum_item(:'unit') #>> '{item,can_retire}')::boolean and not t_allowed(retire_curriculum_item(:'unit')), 'A teacher isn''t offered to take a District Approved material off the list, and can''t');
select set_config('request.jwt.claim.sub', :'ADIR', false);
select t_ok((curriculum_item(:'unit') #>> '{item,can_retire}')::boolean, 'The office that approves is');
select t_ok(t_allowed(retire_curriculum_item(:'unit', 'Replaced by the new unit')), 'It takes it off');
select t_ok(not exists (select 1 from jsonb_array_elements(curriculum_library() -> 'items') i where i ->> 'id' = :'unit'), 'and the library no longer lists it');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok((select a ->> 'can_end' from jsonb_array_elements(curriculum_library() -> 'agreements') a where a ->> 'id' = :'agr') = 'true', 'The teacher sees the agreement can be ended');
select t_ok(t_allowed(end_supplemental_agreement(:'agr')), 'and ends it');
select t_ok((select a ->> 'status' || '/' || (a ->> 'can_end') from jsonb_array_elements(curriculum_library() -> 'agreements') a where a ->> 'id' = :'agr') = 'ended/false', 'It shows as ended');
reset role;
