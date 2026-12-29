-- fixture: none
-- SIS safeguards (0152): masking, logged reveal, field encryption, the export service, shares, emergency access
-- and access reviews. The failure this guards against is the one behind the largest student-data breaches:
-- a valid login plus a bulk export, with nothing in between.
\set SUPT '00000000-0000-0000-0000-000000000002'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set AP   '00000000-0000-0000-0000-000000000021'
\set TCH  '00000000-0000-0000-0000-000000000022'
\set STUD '00000000-0000-0000-0000-000000000032'
\set PRN2 '00000000-0000-0000-0000-000000000034'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set BEN  'f0000000-0000-0000-0000-000000000002'
\set MOM  'f1000000-0000-0000-0000-000000000001'
\set RBE  'c0000000-0000-0000-0000-000000000001'
\set OAK  'c0000000-0000-0000-0000-000000000002'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0001', false);

insert into auth.users (id) values (:'PRIN'), (:'AP'), (:'TCH'), (:'STUD'), (:'PRN2');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3), (:'AP', :'AP', 'Ana Assistant', 'Assistant Principal', 2),
  (:'TCH', :'TCH', 'Tia Teacher', 'Teacher', 1), (:'STUD', :'STUD', 'Sal Student', 'Director', 3),
  (:'PRN2', :'PRN2', 'Otis Oak', 'Principal', 3);
insert into records (id, kind, key, name) values (:'RBE', 'location', 'RBE', 'Riverbend Elementary'), (:'OAK', 'location', 'OAK', 'Oak Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', :'RBE'), ('campus_oak', 'Oak Middle', 'campus', 'supt', :'PRN2', :'OAK');
insert into org_units (id, name, kind, reports_to, head_person) values ('student_services', 'Student Services', 'department', 'cao', :'STUD');
insert into department_stacks values ('student_services', 'student');
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'AP', 'campus_rbe', 'Assistant Principal', :'PRIN'),
  (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'), (:'STUD', 'student_services', 'Director', :'SUPT'), (:'PRN2', 'campus_oak', 'Principal', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', '2016-03-09', '4', :'RBE'), (:'BEN', 'S-2001', 'Ben', 'Sample', '2013-05-02', '7', :'OAK');
insert into guardians (id, full_name, email, phone, address) values (:'MOM', 'Maria Sample', 'maria@example.org', '512-555-0142', '12 Elm St');
insert into student_guardians (student, guardian, relationship, is_primary) values (:'AVA', :'MOM', 'parent', true);
insert into students (local_id, first_name, last_name, birth_date, grade, campus)
  select 'S-3' || lpad(g::text, 3, '0'), 'Kid' || g, 'Bulk', '2015-01-01', '5', :'RBE' from generate_series(1, 60) g;

-- Every student and guardian column has a class, so nothing new is unclassified by accident.
select t_ok(not exists (select 1 from information_schema.columns c where c.table_schema = 'public' and c.table_name in ('students', 'guardians')
                and c.column_name not in ('id', 'org_id', 'created_at', 'created_by', 'auth_user_id')
                and not exists (select 1 from sis_fields f where f.tbl = c.table_name and f.col = c.column_name)),
  'Every personal column on students and guardians has a class in sis_fields');
select t_ok(sis_mask('512-555-0142', 'last4') = '•••• 0142' and sis_mask('2016-03-09', 'year') = '2016' and sis_mask('12 Elm St', 'hidden') = '••••••',
  'Masks show the last four, the year, or nothing');
select t_ok(sis_ai_allowed('students', 'first_name') and not sis_ai_allowed('students', 'birth_date') and not sis_ai_allowed('guardians', 'address')
  and not sis_ai_allowed('students', 'no_such_column'), 'The assistant is never given a restricted or unclassified field');

-- The browser role cannot select a restricted column at all.
select t_ok(not has_column_privilege('authenticated', 'students', 'birth_date', 'select') and not has_column_privilege('authenticated', 'guardians', 'phone', 'select')
  and not has_column_privilege('authenticated', 'guardians', 'address', 'select') and not has_column_privilege('authenticated', 'guardians', 'email', 'select')
  and has_column_privilege('authenticated', 'students', 'last_name', 'select'),
  'Signed-in browsers can read names but not dates of birth, phones, emails or addresses');

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok((select x ->> 'born' from jsonb_array_elements(student_roster()) x where x ->> 'local_id' = 'S-1001') = '2016',
  'The roster shows the birth year only');
select t_ok((select x #>> '{adults,0,phone}' from jsonb_array_elements(student_roster()) x where x ->> 'local_id' = 'S-1001') = '•••• 0142',
  'The roster shows a masked phone');
select t_ok(not exists (select 1 from jsonb_array_elements(student_roster()) x where x ->> 'local_id' = 'S-2001'), 'A principal''s roster holds only their campus');

-- Reveal: a reason, a scope check and a log line.
select t_ok(not t_allowed(reveal_student_field('students', 'birth_date', :'AVA', '')), 'Revealing needs a reason');
select t_ok(reveal_student_field('students', 'birth_date', :'AVA', 'Checking age for enrollment') ->> 'value' = '2016-03-09', 'With a reason the principal sees the date of birth');
select t_ok(reveal_student_field('guardians', 'phone', :'MOM', 'Calling home about pickup') ->> 'value' = '512-555-0142', 'And a parent''s phone');
select t_ok(not t_allowed(reveal_student_field('students', 'birth_date', :'BEN', 'Curious')), 'Not for a student at another campus');
select t_ok(not t_allowed(reveal_student_field('people', 'full_name', :'PRIN', 'x')), 'Only registered student fields can be revealed');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(reveal_student_field('students', 'birth_date', :'AVA', 'I want to know')), 'A teacher can''t reveal a masked field');
reset role;
select t_ok((select count(*) from sensitive_access_log where action = 'reveal' and person = :'PRIN') = 2, 'Each reveal is logged with who and why, and refusals reveal nothing');

-- Encryption: ciphertext at rest, a per-district key, named roles to read, and no key means no write.
create temp table t_secret (c bytea); grant all on t_secret to k12_app;
insert into t_secret select sis_encrypt('Speech impairment');
select t_ok((select position('Speech' in encode(c, 'escape')) from t_secret) = 0, 'An encrypted field is ciphertext in the table');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(sis_decrypt((select c from t_secret), :'AVA', 'test.field') = 'Speech impairment', 'A principal (a named role) reads it back');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(sis_decrypt((select c from t_secret), :'AVA', 'test.field') is null, 'A teacher gets nothing');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(sis_decrypt((select c from t_secret), :'AVA', 'test.field') is null, 'A principal at another campus gets nothing');
select t_ok((select count(*) from sensitive_access_log where action = 'decrypt') = 1, 'Decrypting is logged');
select set_config('k12.sis_key', '', false);
do $$ begin perform sis_encrypt('x'); raise exception 'FAIL - encrypted with no key';
exception when others then if sqlerrm like 'FAIL%' then raise; end if; raise notice 'ok - With no key, nothing highly restricted can be saved (%)', sqlerrm; end $$;
select set_config('k12.sis_key', 'another-key-another-key-another-key-0002', false);
do $$ declare v text; begin
  begin select extensions.pgp_sym_decrypt(c, _sis_key()) into v from t_secret; exception when others then v := null; end;
  perform t_ok(v is null, 'A different key cannot read the field');
end $$;
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0001', false);
select t_ok(not has_function_privilege('authenticated', 'sis_decrypt(bytea, uuid, text)', 'execute') and not has_function_privilege('authenticated', '_sis_key()', 'execute')
  and not has_function_privilege('authenticated', 'student_share(text, jsonb)', 'execute'), 'Browsers can''t call decrypt, the key or a share');

-- Emergency access: time-limited, reasoned, and it tells the department head.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(break_glass(:'AVA', 'There is an emergency here')), 'A teacher has no emergency access');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(not t_allowed(break_glass(:'AVA', 'There is an emergency here')), 'Nor a principal at another campus');
reset role;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'AP')::text, false);
delete from role_capabilities where base = 'Assistant Principal' and capability = 'sis.programs.view';
select t_ok(not _sis_high_ok(:'AVA'), 'Without the named-role permission the record is closed');
set role authenticated;
select t_ok(not t_allowed(break_glass(:'AVA', 'short')), 'Emergency access needs a real reason');
select t_ok(t_allowed(break_glass(:'AVA', 'Student injured, need the health plan now')), 'With one, it opens');
reset role;
select t_ok(_sis_high_ok(:'AVA') and not _sis_high_ok(:'BEN'), 'It opens that one student''s record only');
select t_ok((select count(*) from notifications where person = :'STUD' and topic = 'student.break_glass') = 1, 'The Director of Student Services is told at once');
update sis_break_glass set ends = now() - interval '1 minute';
select t_ok(not _sis_high_ok(:'AVA'), 'And it runs out');
update settings set value = 'false' where key = 'sis_break_glass_enabled';
set role authenticated;
select t_ok(not t_allowed(break_glass(:'AVA', 'Student injured, need the health plan now')), 'A district can turn emergency access off');

-- Exports: purpose and destination, small plain ones go through, big or restricted ones wait for someone else.
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(request_student_export('roster', 'Field trip sign-in sheet', 'Printed')), 'A teacher can''t export student data');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(not t_allowed(request_student_export('roster', '', '')), 'An export needs a purpose and a destination');
select t_ok(request_student_export('roster', 'Field trip sign-in sheet', 'Printed', null, array[:'AVA']::uuid[]) ->> 'status' = 'Ready', 'A small roster is ready at once');
select t_ok(request_student_export('roster', 'Whole campus roster for the yearbook', 'Yearbook vendor') ->> 'status' = 'Waiting', 'More than 50 students waits for a second person');
select t_ok(request_student_export('contacts', 'Call list for the field trip', 'Printed', null, array[:'AVA']::uuid[]) ->> 'status' = 'Waiting', 'Restricted fields wait however few students');
select t_ok(not t_allowed(request_student_export('roster', 'Students at the other campus', 'Printed', :'OAK')), 'Never students outside your campuses');
select t_ok(not t_allowed(decide_student_export((select id from sis_exports where kind = 'contacts'), true)), 'Nobody approves their own export');
select t_ok(not t_allowed(download_student_export((select id from sis_exports where kind = 'contacts'))), 'A waiting export can''t be downloaded');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(not t_allowed(decide_student_export((select id from sis_exports where kind = 'contacts' limit 1), true)), 'A principal elsewhere can''t approve it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(t_allowed(decide_student_export((select id from sis_exports where kind = 'contacts'), true)), 'The Director of Student Services approves it');
select t_ok(not t_allowed(download_student_export((select id from sis_exports where kind = 'contacts'))), 'Only whoever asked downloads it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(download_student_export((select id from sis_exports where kind = 'contacts')) #>> '{rows,0,phone}' = '512-555-0142', 'Approved, the requester gets the rows');
select t_ok(not t_allowed(download_student_export((select id from sis_exports where kind = 'contacts'))), 'Once');
reset role;
select t_ok((select count(*) from sensitive_access_log where action = 'export' and student = :'AVA') = 1, 'The export is logged against each student in it');
update settings set value = 'false' where key = 'sis_export_restricted_enabled';
set role authenticated;
select t_ok(not t_allowed(request_student_export('contacts', 'Call list for the field trip', 'Printed', null, array[:'AVA']::uuid[])), 'A district can turn restricted exports off');
reset role;

-- Shares: off until the district turns one on, and never more than the listed fields.
select t_ok(not t_allowed(student_share('transportation.riders')), 'A share is off by default');
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(not t_allowed(set_student_share('transportation.riders', true)), 'A principal can''t switch a share on');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(t_allowed(set_student_share('transportation.riders', true)), 'The Director of Student Services can');
reset role;
select t_ok(jsonb_array_length(student_share('transportation.riders', jsonb_build_object('campus', :'OAK')) -> 'rows') = 1, 'Turned on, the stack gets its riders');
select t_ok(not (student_share('transportation.riders') #> '{rows,0}') ?| array['birth_date', 'local_id', 'email'], 'And nothing it did not need');

-- The screen's overview: staff only, and the log only for whoever manages protection.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(jsonb_array_length(sis_protection_overview() -> 'log') = 0 and jsonb_array_length(sis_protection_overview() -> 'fields') > 5, 'A principal sees the classes but not the access log');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(jsonb_array_length(sis_protection_overview() -> 'log') > 3, 'The Director of Student Services sees the access log');
reset role;

-- Access reviews: unconfirmed access lapses.
set role authenticated;
select t_ok(t_allowed(open_sis_access_review(current_date + 1)), 'The Director opens an access review');
select t_ok(not t_allowed(confirm_sis_access((select id from sis_access_reviews), :'STUD', 'sis.export')), 'Nobody confirms their own access');
select t_ok(t_allowed(confirm_sis_access((select id from sis_access_reviews), :'PRIN', 'sis.export')), 'They confirm the principal''s export permission');
reset role;
-- Nobody's access ends at a review nobody was warned about (0816): the first look says so and gives 14 more days.
update sis_access_reviews set due = current_date - 1;
select close_sis_access_reviews() as first \gset
select t_ok(:first = 0 and (select closed_at is null and due > current_date from sis_access_reviews)
            and (select count(*) from notifications where topic = 'student.access_review' and person = :'STUD') = 1, 'Past its date with nobody warned, the review waits and its opener is told');
update sis_access_reviews set due = current_date - 1;
select t_ok(close_sis_access_reviews() > 0, 'Past its due date the review closes');
select t_ok(has_capability(:'PRIN', 'sis.export') and not has_capability(:'PRIN', 'sis.reveal'), 'Confirmed access stays; unconfirmed access lapses');

select t_ok(not has_capability(:'STUD', 'sis.protect.manage'), 'Even the reviewer''s own access lapses unless someone else confirms it');

-- 0162: whoever manages an area holds the permission its menu item asks for.
select t_ok(not exists (select 1 from sis_role_defaults d join (values ('sis.attendance.manage', 'sis.attendance.take'), ('sis.grades.manage', 'sis.grades.post'),
    ('sis.discipline.manage', 'sis.discipline.report'), ('sis.programs.manage', 'sis.programs.refer')) v(manage, menu) on v.manage = d.capability
  where not exists (select 1 from sis_role_defaults x where x.base = d.base and x.capability = v.menu)), 'Every role that manages an SIS area can open its screen');
select t_ok(has_capability('00000000-0000-0000-0000-000000000032', 'sis.grades.post') and has_capability('00000000-0000-0000-0000-000000000032', 'sis.discipline.report'), 'so the Director of Student Services sees Report cards and Discipline');
