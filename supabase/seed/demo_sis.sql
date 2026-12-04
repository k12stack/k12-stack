-- Demo district: the SIS (work order 2026-12-04). Synthetic only; never run in a real district.
-- Run after demo_students.sql and demo_learning.sql. Each phase of the wave adds its own block below.

-- The demo needs an encryption key to show highly restricted fields. Where there is a vault (Supabase) the key is a
-- vault secret; on a plain local database it is a random database setting. Either way it is made here, never written here.
do $key$
declare k text;
begin
  begin execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_sis_key'' limit 1' into k; exception when others then k := null; end;
  if k is null then
    begin execute 'select vault.create_secret(encode(extensions.gen_random_bytes(32), ''hex''), ''k12_sis_key'', ''K12 Stack: student field encryption (demo)'')';
    exception when others then
      k := coalesce(nullif(current_setting('k12.sis_key', true), ''), encode(extensions.gen_random_bytes(32), 'hex'));
      execute format('alter database %I set k12.sis_key = %L', current_database(), k);
      perform set_config('k12.sis_key', k, false);
    end;
  end if;
end $key$;

-- ---------------------------------------------------------------- phase 0: safeguards
do $p0$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  maya uuid := 'd1000000-0000-0000-0000-000000000001';   -- Riverbend principal
  sec uuid := 'd2000000-0000-0000-0000-000000000003';    -- Riverbend administrative assistant
  dss uuid := 'd0000000-0000-0000-0000-000000000041';
  s_mia uuid := 'd5000000-0000-0000-0000-000000000001';
  rbe uuid; kids uuid[];
begin
  perform set_config('k12.org', t::text, true);
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  insert into people (id, full_name, title, level, email, demo, org_id)
    values (dss, 'Demo Director of Student Services', 'Director of Student Services', 3, 'student.services@demo.k12stack.org', true, t)
    on conflict (id) do nothing;
  insert into role_assignments (person_id, department_id, role, supervisor, org_id)
    select dss, 'student_services', 'Director', (select head_person from org_units where org_id = t and id = 'student_services'), t
     where not exists (select 1 from role_assignments where org_id = t and person_id = dss);
  update org_units set head_person = dss where org_id = t and id = 'student_services';
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('student_records_principal', 'Student Records Stack', 'A principal''s view: attendance, discipline, schedules and special programs at one campus.', maya, 88, 'student_records', 'Principal', false),
    ('student_records_director', 'Student Records Stack', 'Student Services: data protection, exports waiting for a second person, the access log and district-wide reports.', dss, 89, 'student_records', 'Director of Student Services', false)
  on conflict (key) do nothing;

  if not exists (select 1 from sis_exports where org_id = t) then
    select array_agg(id) into kids from students where org_id = t and campus = rbe and status = 'enrolled';
    insert into sis_exports (id, kind, purpose, destination, classes, campus, row_count, status, requested_by, requested_at, org_id) values
      ('d9000000-0000-0000-0000-000000000001', 'contacts', 'Call list for the grade 3 field trip on Friday', 'Printed for the trip lead', '{directory,education,restricted}', rbe, cardinality(kids), 'Waiting', sec, now() - interval '2 hours', t),
      ('d9000000-0000-0000-0000-000000000002', 'roster', 'Sign-in sheet for family night', 'Printed', '{directory,education}', rbe, 8, 'Downloaded', sec, now() - interval '3 days', t);
    insert into sis_export_students (export, student, org_id) select 'd9000000-0000-0000-0000-000000000001', unnest(kids), t;
    insert into sis_export_students (export, student, org_id) select 'd9000000-0000-0000-0000-000000000002', unnest(kids[1:8]), t;
    insert into sensitive_access_log (person, student, action, field, reason, at, org_id) values
      (sec, s_mia, 'reveal', 'guardians.phone', 'Calling home about early pickup', now() - interval '1 day', t),
      (maya, s_mia, 'reveal', 'students.birth_date', 'Checking age for a program', now() - interval '4 days', t);
  end if;
end $p0$;
