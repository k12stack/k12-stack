-- Core Legal & Governance Engine, phase 5: parent and guardian rights.
-- Ports the reference model's ParentPortal scenarios, plus primary-caregiver invitations (docs/design/lms-family-access.md).
\set SUPT '00000000-0000-0000-0000-000000000002'
\set ARCH '00000000-0000-0000-0000-000000000001'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set SEC  '00000000-0000-0000-0000-000000000021'
\set OTHER '00000000-0000-0000-0000-000000000022'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set GB   'e0000000-0000-0000-0000-000000000002'
\set GMA  'e0000000-0000-0000-0000-000000000003'
\set GC   'e0000000-0000-0000-0000-000000000004'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set LEO  'f0000000-0000-0000-0000-000000000002'
\set ZOE  'f0000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- Two campuses, a principal and office staff at one, a principal at the other
insert into auth.users (id) values (:'PRIN'), (:'SEC'), (:'OTHER'), (:'GA'), (:'GB'), (:'GMA'), (:'GC');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3), (:'SEC', :'SEC', 'Sue Office', 'Administrative Assistant', 2),
  (:'OTHER', :'OTHER', 'Olu Other', 'Principal', 3);
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary'),
  ('c0000000-0000-0000-0000-000000000002', 'location', 'LMS', 'Lakeview Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001'),
  ('campus_lms', 'Lakeview Middle', 'campus', 'supt', :'OTHER', 'c0000000-0000-0000-0000-000000000002');
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'SEC', 'campus_rbe', 'Administrative Assistant', :'PRIN'),
  (:'OTHER', 'campus_lms', 'Principal', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '10 years', '4', 'c0000000-0000-0000-0000-000000000001'),
  (:'LEO', 'S-1002', 'Leo', 'Sample', current_date - interval '18 years', '12', 'c0000000-0000-0000-0000-000000000001'),
  (:'ZOE', 'S-2001', 'Zoe', 'Other', current_date - interval '12 years', '6', 'c0000000-0000-0000-0000-000000000002');
insert into guardians (id, auth_user_id, full_name, email, address) values
  (:'GA', :'GA', 'Parent A', 'a@example.org', '1 Elm St'), (:'GB', :'GB', 'Parent B', 'b@example.org', '9 Oak St'),
  (:'GC', :'GC', 'Not Verified', 'c@example.org', null);
insert into documents (id, title, kind, sha256, created_by) values ('d3000000-0000-0000-0000-000000000001', 'Order', 'court_order', repeat('a', 64), :'SEC');

set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('legal_counsel', :'MIKE', 'Engagement letter 2027-01');

-- ===== The campus verifies parents =====
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok(not t_allowed(verify_guardian(:'AVA', :'GA', 'parent')), 'A principal at another campus can''t verify this student''s parents');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(not t_allowed(verify_guardian(:'AVA', :'GA', 'parent')), 'A parent can''t verify themselves');
select t_ok(not t_allowed(set_primary_caregiver(:'AVA', :'GA')), 'A parent can''t make themselves the primary caregiver');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok(t_allowed(verify_guardian(:'AVA', :'GA', 'parent', true, true)), 'The campus office verifies Parent A, with pickup and emergency contact');
select t_ok(t_allowed(verify_guardian(:'AVA', :'GB', 'parent')), 'The campus office verifies Parent B');
select t_ok(not t_allowed(verify_guardian(:'AVA', :'GB', 'uncle')), 'The relationship must be parent, guardian or acting as parent');
select t_ok(t_allowed(set_primary_caregiver(:'AVA', :'GA')), 'The campus sets Parent A as primary caregiver');
select t_allowed(verify_guardian(:'LEO', :'GA', 'parent'));
reset role;
insert into student_guardians (student, guardian, relationship, identity_verified) values (:'AVA', :'GC', 'parent', false);
set role authenticated;

-- ===== Noncustodial parent and the independent categories =====
select set_config('request.jwt.claim.sub', :'GB', false);
select (parent_permissions(:'AVA', :'GB') -> 'permissions') as pb \gset
select t_ok(:'pb'::jsonb -> 'view_education_records' ->> 'state' = 'allowed', 'A parent without primary possession keeps education-record access (34 CFR §99.4)');
select t_ok(:'pb'::jsonb -> 'authorized_pickup' ->> 'state' = 'denied', 'Pickup is only for people the campus designates');
select t_ok(:'pb'::jsonb -> 'educational_decisions' ->> 'state' <> 'allowed', 'Records access doesn''t imply decision-making');
select t_ok(not t_allowed(parent_permissions(:'AVA', :'GA')), 'A parent can''t look up the other parent''s permissions');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(parent_permissions(:'AVA', :'GA') -> 'permissions' -> 'authorized_pickup' ->> 'state' = 'allowed', 'The designated parent may pick up');
select set_config('request.jwt.claim.sub', :'GC', false);
select t_ok((select bool_and(v ->> 'state' = 'denied') from jsonb_each(parent_permissions(:'AVA', :'GC') -> 'permissions') x(k, v)),
  'A parent whose identity isn''t verified gets nothing');

-- ===== A pickup order: uploaded, then reviewed =====
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok(not t_allowed(upload_court_order(:'AVA', null, 'nothash', 'Fort Bend County 387th', 'C-1', current_date - 1, current_date + 365, '[]')),
  'An order needs its document hash');
select upload_court_order(:'AVA', 'd3000000-0000-0000-0000-000000000001', repeat('a', 64), 'Fort Bend County 387th', 'C-1', current_date - 1, current_date + 365,
  jsonb_build_array(jsonb_build_object('guardian', :'GB', 'permission', 'authorized_pickup', 'effect', 'deny', 'order_reference', '§4.2'))) as o1 \gset
select t_ok((:'o1'::jsonb ->> 'allowed')::boolean, 'The campus files a pickup order');
select (:'o1'::jsonb ->> 'id') as o1id \gset
select t_ok(exists (select 1 from record_classifications where table_name = 'court_orders' and record_id = :'o1id' and series_number = 'SD3200-03'),
  'The order is a custody document (Schedule SD3200-03)');
select t_ok((parent_permissions(:'AVA', :'GB') -> 'permissions' -> 'authorized_pickup' ->> 'state') = 'LEGAL REVIEW REQUIRED', 'Before review the category says it needs review');
select t_ok((parent_permissions(:'AVA', :'GB') -> 'permissions' -> 'view_education_records' ->> 'state') = 'allowed', 'and nothing else changes');
select t_ok(not t_allowed(review_court_order(:'o1id', 'reviewed', 'Confirmed §4.2')), 'The person who filed the order can''t review it');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(review_court_order(:'o1id', 'reviewed', 'Confirmed §4.2')), 'The principal doesn''t review orders while the district requires legal review');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(review_court_order(:'o1id', 'reviewed', 'x')), 'The System Architect never reviews orders');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(review_court_order(:'o1id', 'reviewed', '')), 'A review records what it found');
select t_ok(t_allowed(review_court_order(:'o1id', 'reviewed', 'Confirmed §4.2: Parent B may not pick up')), 'Legal counsel reviews the order');
select parent_permissions(:'AVA', :'GB') as r1 \gset
select t_ok(:'r1'::jsonb -> 'permissions' -> 'authorized_pickup' ->> 'state' = 'denied', 'After review, pickup is denied');
select t_ok(:'r1'::jsonb -> 'permissions' -> 'view_education_records' ->> 'state' = 'allowed', 'A pickup restriction doesn''t remove records access');
select t_ok(:'r1'::jsonb -> 'flags' ->> 0 like 'CF-001%', 'Conflict CF-001 is flagged for counsel');

-- ===== A records order: unreviewed keeps access; reviewed revokes only that category =====
select set_config('request.jwt.claim.sub', :'SEC', false);
select (upload_court_order(:'AVA', null, repeat('b', 64), 'Fort Bend County 387th', 'C-2', current_date - 1, null,
  jsonb_build_array(jsonb_build_object('guardian', :'GB', 'permission', 'view_education_records', 'effect', 'deny')))) ->> 'id' as o2 \gset
select set_config('request.jwt.claim.sub', :'GB', false);
select (parent_permissions(:'AVA', :'GB') -> 'permissions' -> 'view_education_records') as v2 \gset
select t_ok(:'v2'::jsonb ->> 'state' = 'LEGAL REVIEW REQUIRED' and (:'v2'::jsonb ->> 'access')::boolean,
  'An unreviewed order shows LEGAL REVIEW REQUIRED and keeps current access');
select t_ok(t_allowed(portal_view(:'AVA', 'grades')), 'so Parent B still sees grades');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select review_court_order(:'o2', 'reviewed', 'Order specifically revokes Parent B''s access to education records, §7');
select set_config('request.jwt.claim.sub', :'GB', false);
select parent_permissions(:'AVA', :'GB') -> 'permissions' as p2 \gset
select t_ok(:'p2'::jsonb -> 'view_education_records' ->> 'state' = 'denied', 'A reviewed specific revocation applies');
select t_ok(:'p2'::jsonb -> 'attend_events' ->> 'state' = 'allowed', 'only to that category');
select t_ok(not t_allowed(portal_view(:'AVA', 'grades')), 'The portal stops showing Parent B grades');
select t_ok(t_allowed(portal_view(:'AVA', 'messages')), 'but Parent B can still message teachers');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(t_allowed(portal_view(:'AVA', 'grades')), 'Parent A is unaffected by an order about Parent B');
select t_ok(parent_permissions(:'AVA', :'GA') -> 'permissions' -> 'contact_restrictions' ->> 'state' = 'allowed', 'including contact restrictions');
select t_ok((select count(*) from disclosure_log where student = :'AVA') >= 2, 'Every portal view is logged');

-- An expired order is flagged and no longer applies
select set_config('request.jwt.claim.sub', :'SEC', false);
select (upload_court_order(:'AVA', null, repeat('c', 64), 'Old court', 'C-0', current_date - 800, current_date - 10,
  jsonb_build_array(jsonb_build_object('guardian', :'GA', 'permission', 'attend_events', 'effect', 'deny')))) ->> 'id' as o3 \gset
select set_config('request.jwt.claim.sub', :'MIKE', false);
select review_court_order(:'o3', 'reviewed', 'Expired order on file');
select set_config('request.jwt.claim.sub', :'GA', false);
select parent_permissions(:'AVA', :'GA') as r3 \gset
select t_ok(:'r3'::jsonb -> 'permissions' -> 'attend_events' ->> 'state' = 'allowed', 'An expired order no longer applies');
select t_ok(:'r3'::jsonb -> 'flags' ->> 0 like '%expired%', 'and is flagged for review');

-- ===== Address redaction (Fam. Code §153.012) =====
select set_config('request.jwt.claim.sub', :'SEC', false);
select (upload_court_order(:'AVA', null, repeat('d', 64), 'Fort Bend County 387th', 'C-3', current_date - 1, current_date + 20,
  jsonb_build_array(jsonb_build_object('guardian', :'GB', 'permission', 'contact_restrictions', 'effect', 'limit')), array[:'GA']::uuid[])) ->> 'id' as o4 \gset
select set_config('request.jwt.claim.sub', :'GB', false);
select t_ok((select address from family_contacts(:'AVA') where guardian = :'GA') is not null, 'Before review nothing is hidden automatically');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select review_court_order(:'o4', 'reviewed', 'Parent A''s residence is confidential, §9');
select t_ok((select count(*) from court_orders_due_for_review() where order_id = :'o4') = 1, 'An order expiring within the reminder window is listed for review');
select set_config('request.jwt.claim.sub', :'GB', false);
select t_ok((select address from family_contacts(:'AVA') where guardian = :'GA') is null, 'Parent B no longer sees Parent A''s address');
select t_ok((select email from family_contacts(:'AVA') where guardian = :'GA') is null, 'Parents never see each other''s contact details');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok((select address from family_contacts(:'AVA') where guardian = :'GA') = '1 Elm St', 'Parent A sees their own address');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok((select address from family_contacts(:'AVA') where guardian = :'GA') = '1 Elm St', 'The campus keeps it');

-- ===== Primary caregiver invitations =====
select set_config('request.jwt.claim.sub', :'GB', false);
select t_ok(not t_allowed(invite_family(:'AVA', 'gma@example.org', 'grandparent', '{grades}')), 'Only the primary caregiver can invite');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(not t_allowed(invite_family(:'AVA', 'gma@example.org', 'grandparent', '{everything}')), 'Scopes come from the list');
select t_ok(not t_allowed(invite_family(:'LEO', 'gma@example.org', 'grandparent', '{grades}')), 'At 18, family access belongs to the student');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok(t_allowed(restrict_contact(:'AVA', 'Bad@Example.org', 'Protective order PO-77')), 'The campus restricts an address');
select set_config('request.jwt.claim.sub', :'GA', false);
select invite_family(:'AVA', 'bad@example.org', 'friend', '{grades}') as bad \gset
select t_ok(not (:'bad'::jsonb ->> 'allowed')::boolean and :'bad'::jsonb ->> 'reason' not like '%order%', 'An invitation to a restricted address is refused without saying why');
reset role;
select t_ok(exists (select 1 from events where name = 'student.family.restricted_invite'), 'and the campus is alerted');
set role authenticated;
select invite_family(:'AVA', 'GMA@example.org', 'grandparent', '{grades,attendance}') as inv \gset
select t_ok((:'inv'::jsonb ->> 'allowed')::boolean and (:'inv'::jsonb ->> 'expires_in_days')::int = 7, 'Parent A invites Grandma for grades and attendance, for 7 days');
select (:'inv'::jsonb ->> 'token') as tok \gset
select t_ok(not exists (select 1 from family_invitations where token_sha256 = :'tok'), 'Only the token''s hash is stored');

-- Someone else with the link can't use it
select set_config('request.jwt.claim.sub', :'GB', false);
select t_ok(not t_allowed(accept_family_invitation(:'tok')), 'The link works only for the address it was sent to');
select t_ok(not t_allowed(accept_family_invitation('nonsense')), 'A made-up link is refused');
-- Grandma signs in for the first time with that email
select set_config('request.jwt.claim.sub', :'GMA', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'GMA', 'email', 'gma@example.org', 'name', 'Grandma')::text, false);
select t_ok(t_allowed(accept_family_invitation(:'tok')), 'Grandma accepts');
select t_ok(not t_allowed(accept_family_invitation(:'tok')), 'The link is single-use');
select id as gid from family_access_grants where invitation = (:'inv'::jsonb ->> 'id')::uuid \gset
reset role;
select t_ok(exists (select 1 from record_classifications where table_name = 'family_access_grants' and record_id = :'gid' and series_number = 'SD3225-02c'),
  'The grant is kept as the parent''s consent (Schedule SD3225-02c)');
set role authenticated;
select t_ok(t_allowed(portal_view(:'AVA', 'grades')), 'Grandma sees grades');
select t_ok(not t_allowed(portal_view(:'AVA', 'discipline')), 'but not discipline, which wasn''t granted');
select t_ok((select count(*) from family_contacts(:'AVA')) = 0, 'Invitees don''t see the family''s contact details');
reset role;
select t_ok((select count(*) from disclosure_log where basis like 'invitation %') = 1, 'Her view is logged as a disclosure under the invitation');
set role authenticated;
select set_config('request.jwt.claims', '', false);
select set_config('request.jwt.claim.sub', :'GB', false);
select t_ok(not t_allowed(change_family_access(:'gid', '{grades,discipline}')), 'Only the primary caregiver changes access');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(t_allowed(change_family_access(:'gid', '{}')), 'Parent A removes Grandma');
select set_config('request.jwt.claim.sub', :'GMA', false);
select t_ok(not t_allowed(portal_view(:'AVA', 'grades')), 'Removal takes effect immediately');
-- An expired invitation
select set_config('request.jwt.claim.sub', :'GA', false);
select invite_family(:'AVA', 'tutor@example.org', 'tutor', '{grades}') ->> 'token' as tok2 \gset
reset role;
update family_invitations set expires_at = now() - interval '1 day' where email = 'tutor@example.org';
set role authenticated;
select t_ok(not t_allowed(accept_family_invitation(:'tok2')), 'An expired invitation can''t be accepted');

-- ===== The 18th birthday =====
select set_config('request.jwt.claim.sub', :'GA', false);
select parent_permissions(:'LEO', :'GA') -> 'permissions' -> 'view_education_records' as l1 \gset
select t_ok(:'l1'::jsonb ->> 'state' = 'LEGAL REVIEW REQUIRED' and not (:'l1'::jsonb ->> 'access')::boolean, 'At 18 the rights belong to the student until a review decides');
select t_ok(parent_permissions(:'LEO', :'GA') -> 'permissions' -> 'attend_events' ->> 'state' = 'allowed', 'Other categories don''t change');
reset role;
select t_ok(open_age18_reviews() = 1, 'A review opens for the student who turned 18');
select t_ok(open_age18_reviews() = 0, 'only once');
select id as rev from student_rights_reviews where student = :'LEO' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(resolve_age18_review(:'rev', 'parent_access_continues', 'x')), 'The campus doesn''t decide the exception');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(resolve_age18_review(:'rev', 'parent_access_continues', '')), 'The decision cites its basis');
select t_ok(t_allowed(resolve_age18_review(:'rev', 'parent_access_continues', 'Leo''s signed consent on file, dated today')), 'Counsel resolves it');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(t_allowed(portal_view(:'LEO', 'grades')), 'With the student''s consent recorded, Parent A sees grades again');

-- ===== Who sees what =====
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok((select count(*) from students) = 1, 'A principal sees only students at their own campus');
select t_ok((select count(*) from court_orders) = 0, 'and no other campus''s court orders');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok((select count(*) from students) = 2, 'A parent sees only their own children');
select t_ok((select count(*) from court_orders) = 0, 'Parents don''t read court orders directly');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from students) = 0, 'The System Architect reads no student records');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from students) = 0, 'Trustees read no student records');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from students) = 0 and not t_allowed(verify_guardian(:'AVA', :'GB', 'parent')), 'Other staff see no students and verify no one');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from court_orders) = 4, 'Legal counsel sees the orders to review');
select set_config('request.jwt.claim.sub', :'GA', false);
do $$ begin
  begin
    insert into students (local_id, first_name, last_name, birth_date) values ('X', 'X', 'X', '2015-01-01');
    raise exception 'FAIL - a parent wrote a student record';
  exception when insufficient_privilege then raise notice 'ok - Writes go only through the server functions';
  end;
end $$;

-- ===== Holds =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(place_hold('Custody dispute', 'other', jsonb_build_object('tables', jsonb_build_array('court_orders', 'students')), 'Pending litigation')), 'Counsel places a hold on court orders and students');
reset role;
do $$ begin
  begin
    delete from court_order_effects; delete from court_orders where order_no = 1;
    raise exception 'FAIL - an order under hold was deleted';
  exception when raise_exception then
    if sqlerrm like '%legal hold%' then raise notice 'ok - A court order under hold can''t be deleted'; else raise; end if;
  end;
end $$;

-- ===== Bulk loading from the enrollment system =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'SEC', false);
select import_rows('students', '[{"student_id":"S-3001","first_name":"Kai","last_name":"New","birth_date":"2016-02-01","grade":"4","campus_key":"RBE"},
                                  {"student_id":"S-3002","first_name":"Lu","last_name":"Far","birth_date":"2014-02-01","campus_key":"LMS"}]', true) as imp \gset
select t_ok((:'imp'::jsonb ->> 'status') = 'Rejected' and (:'imp'::jsonb ->> 'errors')::int = 1, 'A row for another campus is refused, so the file is rejected');
select import_rows('students', '[{"student_id":"S-3001","first_name":"Kai","last_name":"New","birth_date":"2016-02-01","grade":"4","campus_key":"RBE"}]', true) as imp \gset
select t_ok((:'imp'::jsonb ->> 'errors')::int = 0, 'Students load for the importer''s own campus');
select import_rows('student_families', '[{"student_id":"S-3001","full_name":"Kim New","email":"kim.new@example.org","relationship":"parent","primary_caregiver":"yes","pickup":"yes"}]', true) as imp2 \gset
select t_ok((:'imp2'::jsonb ->> 'errors')::int = 0, 'Verified parents load with the primary caregiver');
select t_ok((select is_primary from student_guardians sg join students s on s.id = sg.student join guardians g on g.id = sg.guardian
              where s.local_id = 'S-3001' and g.email = 'kim.new@example.org'), 'and the primary caregiver is set');
reset role;
