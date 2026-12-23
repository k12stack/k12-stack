-- One campus, two teachers, a principal, Curriculum and Instruction, two students and a parent each, and a class with its
-- teacher and both students. Loaded by the classroom tests (0400 to 0403). Synthetic.
\set SUPT '00000000-0000-0000-0000-000000000002'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set TCH  '00000000-0000-0000-0000-000000000023'
\set TCH2 '00000000-0000-0000-0000-000000000024'
\set OTHER '00000000-0000-0000-0000-000000000022'
\set CNI  '00000000-0000-0000-0000-000000000025'
\set SA   '50000000-0000-0000-0000-00000000000a'
\set SB   '50000000-0000-0000-0000-00000000000b'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set GB   'e0000000-0000-0000-0000-000000000002'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set BO   'f0000000-0000-0000-0000-000000000002'
\set ORG  'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);
insert into auth.users (id) values (:'PRIN'), (:'TCH'), (:'TCH2'), (:'OTHER'), (:'CNI'), (:'SA'), (:'SB'), (:'GA'), (:'GB');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'pat@d.example'), (:'TCH', :'TCH', 'Terry Teacher', 'Teacher', 2, 'terry@d.example'),
  (:'TCH2', :'TCH2', 'Tina Other', 'Teacher', 2, 'tina@d.example'), (:'OTHER', :'OTHER', 'Olu Other', 'Principal', 3, 'olu@d.example'),
  (:'CNI', :'CNI', 'Cam Curriculum', 'Director of Curriculum and Instruction', 3, 'cam@d.example');
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary'),
  ('c0000000-0000-0000-0000-000000000002', 'location', 'LMS', 'Lakeview Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001'),
  ('campus_lms', 'Lakeview Middle', 'campus', 'supt', :'OTHER', 'c0000000-0000-0000-0000-000000000002');
insert into org_units (id, name, kind, reports_to) values ('curriculum_instruction', 'Curriculum and Instruction', 'department', 'supt') on conflict do nothing;
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'), (:'TCH2', 'campus_rbe', 'Teacher', :'PRIN'),
  (:'OTHER', 'campus_lms', 'Principal', :'SUPT'), (:'CNI', 'curriculum_instruction', 'Director', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, auth_user_id) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SA'),
  (:'BO', 'S-1002', 'Bo', 'Sample', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SB');
insert into guardians (id, auth_user_id, full_name, email) values (:'GA', :'GA', 'Parent A', 'a@example.org'), (:'GB', :'GB', 'Parent B', 'b@example.org');
insert into student_guardians (student, guardian, relationship, identity_verified, is_primary) values (:'AVA', :'GA', 'parent', true, true), (:'BO', :'GB', 'parent', true, true);
grant select, insert on storage.objects to authenticated;      -- as on Supabase; the policies decide which rows
-- Sign in as someone; store a file the way the browser does (path, storage, record); its id
create function who(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', p::text, false) $$;
create function put_file(p_name text, p_seed text, p_bytes bigint, p_assignment uuid, p_class uuid) returns uuid language plpgsql as $$
declare r jsonb := learning_file_path(p_name, encode(sha256(p_seed::bytea), 'hex'), p_bytes, p_assignment, p_class);
begin
  if not (r ->> 'allowed')::boolean then raise exception '%', r ->> 'reason'; end if;
  insert into storage.objects (bucket_id, name) values ('learning-files', r ->> 'path');
  r := add_learning_file(r ->> 'path', p_name, p_bytes);
  if not (r ->> 'allowed')::boolean then raise exception '%', r ->> 'reason'; end if;
  return (r -> 'file' ->> 'id')::uuid;
end $$;
create function ids(variadic p uuid[]) returns jsonb language sql as $$ select jsonb_agg(jsonb_build_object('id', x)) from unnest(p) x $$;
-- What the database says when it refuses a statement; null when it runs
create function t_error(p text) returns text language plpgsql as $$ begin execute p; return null; exception when others then return sqlerrm; end $$;
grant execute on function t_error(text), who(uuid), put_file(text, text, bigint, uuid, uuid), ids(uuid[]) to authenticated;
set role authenticated;
select who(:'CNI');
select save_course('MATH3', 'Math, Grade 3', 'Mathematics', '{3}'), save_standard('Test', 'T3.1', 'Test standard one (synthetic)', 'Mathematics', '3'),
  save_standard('Test', 'T3.2', 'Test standard two (synthetic)', 'Mathematics', '3'), save_session('2026-27', 'school_year', current_date - 100, current_date + 150),
  save_session('2027-28', 'school_year', current_date + 200, current_date + 480);
select id as s1 from standards where code = 'T3.1' \gset
select id as s2 from standards where code = 'T3.2' \gset
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2026-27', '01', '1', 'terry@d.example') ->> 'id' as cls \gset
select enroll_student(:'cls', 'S-1001'), enroll_student(:'cls', 'S-1002');
select who(:'TCH');
