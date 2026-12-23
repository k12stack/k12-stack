-- The superintendent reads everything, after the notice where a record is protected, and changes nothing by it
-- (0224, work order 2026-12-10 tasks 3, 3a and 3b). Runs on the whole demo district, asking the database the way a
-- browser does: a table read and a STABLE function call arrive in a read-only transaction, anything else read-write.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not exists (select 1 from demo_personas group by stack having count(*) filter (where is_default) <> 1)
            and (select count(*) from demo_personas where key like 'supt\_%' and not is_default) = 17,
  'In the whole demo every stack still opens as exactly one role, and the superintendent login is never that role');
insert into auth.users (id, is_anonymous) select md5('sr' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sr' || key)::uuid, key from demo_personas where person is not null;
create or replace function sr_claim(p_persona text) returns text language sql immutable as $$
  select json_build_object('sub', md5('sr' || p_persona)::uuid, 'is_anonymous', true)::text
$$;
create temp table sr_tot as
  select 'pay_runs' rel, (select count(*) from pay_runs)::int n union all select 'payroll_people', (select count(*) from payroll_people)
  union all select 'pay_run_lines', (select count(*) from pay_run_lines) union all select 'deposit_elections', (select count(*) from deposit_elections)
  union all select 'tasks', (select count(*) from tasks) union all select 'audit_log', (select count(*) from audit_log)
  union all select 'requisitions', (select count(*) from requisitions) union all select 'purchase_orders', (select count(*) from purchase_orders)
  union all select 'work_orders', (select count(*) from work_orders) union all select 'invoices', (select count(*) from invoices)
  union all select 'students', (select count(*) from students) union all select 'guardians', (select count(*) from guardians)
  union all select 'grades', (select count(*) from grades) union all select 'class_enrollments', (select count(*) from class_enrollments)
  union all select 'court_orders', (select count(*) from court_orders) union all select 'submissions', (select count(*) from submissions)
  union all select 'notifications', (select count(*) from notifications) union all select 'classes', (select count(*) from classes);
grant select on sr_tot to authenticated;
-- A capability, asked the way a screen asks it: through my_capabilities for the capability's own stack.
create or replace function sr_can(p_cap text) returns boolean language sql as $$
  select my_capabilities((select app_id from capabilities where key = p_cap)) ? p_cap $$;
create or replace function sr_n(p_rel text) returns int language sql as $$ select n from sr_tot where rel = p_rel $$;
select t_ok((select bool_and(n > 0) from sr_tot), 'The demo district has rows in every table this test counts');
select t_ok((select level from people where id = 'd0000000-0000-0000-0000-0000000000f5') = 5
            and (select head_person from org_units where id = 'supt') = 'd0000000-0000-0000-0000-0000000000f5',
  'The demo district has a superintendent, level 5, at the top of the org chart');
select t_ok((select count(*) from demo_personas where person = 'd0000000-0000-0000-0000-0000000000f5')
            = (select count(distinct stack) from demo_personas where stack <> 'core'),
  'The superintendent has a seat in every stack the demo opens');

-- ------------------------------------------------------------------ structure
select t_ok(not exists (
  select 1 from pg_class c
   where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and has_any_column_privilege('authenticated', c.oid, 'select')
     and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped)
     and exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.permissive = 'PERMISSIVE'
                    and p.cmd in ('SELECT', 'ALL') and p.policyname <> 'superintendent_reads' and ('authenticated' = any (p.roles) or 'public' = any (p.roles)))
     and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.policyname = 'superintendent_reads'
                        and p.cmd = 'SELECT' and p.qual ~ 'reads_all\(\)')
     -- each person's own rows, on purpose (0224 lists the reason for each)
     and c.relname not in ('account_hats', 'demo_sessions', 'org_members', 'user_org', 'application_index', 'notifications', 'notification_prefs', 'grading_reminders', 'staff_locations', 'wo_drafts')),
  'Every district table staff read directly is also read by the superintendent, reading: '
  || coalesce((select string_agg(c.relname, ', ') from pg_class c
       where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and has_any_column_privilege('authenticated', c.oid, 'select')
         and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped)
         and exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.permissive = 'PERMISSIVE'
                        and p.cmd in ('SELECT', 'ALL') and p.policyname <> 'superintendent_reads' and ('authenticated' = any (p.roles) or 'public' = any (p.roles)))
         and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.policyname = 'superintendent_reads')
         and c.relname not in ('account_hats', 'demo_sessions', 'org_members', 'user_org', 'application_index', 'notifications', 'notification_prefs', 'grading_reminders', 'staff_locations', 'wo_drafts')), 'none missing'));

select t_ok(not exists (select 1 from pg_policies where schemaname = 'public' and policyname = 'superintendent_reads'
                         and (cmd <> 'SELECT' or permissive <> 'PERMISSIVE' or qual !~ '^\s*\(\s*SELECT reads_all\(\) AS reads_all\)\s*$')),
  'The superintendent''s rule is a read rule and nothing else, on every table that carries it');

select t_ok(not exists (
  select 1 from (select distinct c.oid, c.relname from pg_constraint k join pg_class c on c.oid = k.conrelid
                  where k.contype = 'f' and k.confrelid in ('students'::regclass, 'guardians'::regclass) and c.relnamespace = 'public'::regnamespace
                 union select oid, relname from pg_class where oid in ('students'::regclass, 'guardians'::regclass)) c
   where has_any_column_privilege('authenticated', c.oid, 'select')
     and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.policyname = 'record_notice'
                        and p.permissive = 'RESTRICTIVE' and p.cmd = 'SELECT' and p.qual ~ 'record_notice_pass\(''student''')),
  'Every table a browser can read that names a student or a guardian waits for the notice: '
  || coalesce((select string_agg(distinct c.relname, ', ') from pg_constraint k join pg_class c on c.oid = k.conrelid
       where k.contype = 'f' and k.confrelid in ('students'::regclass, 'guardians'::regclass) and c.relnamespace = 'public'::regnamespace
         and has_any_column_privilege('authenticated', c.oid, 'select')
         and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.policyname = 'record_notice')), 'none missing'));

select t_ok((select count(*) from capabilities where app_id = 'student_records' and record_class is distinct from 'student' and key not in ('sis.outlook.manage', 'sis.areas.adopt', 'sis.events.manage')) = 0
            and (select record_class from capabilities where key = 'learning.class.teach') = 'student'
            and (select count(*) from capabilities where app_id in ('hr', 'technology', 'campus') and record_class is not null and key <> 'technology.checkout.manage') = 0
            and (select record_class from capabilities where key = 'technology.checkout.manage') = 'student',
  'Every Student Records capability, the classroom ones that open a roster, and Technology''s check-out (0378), is marked as opening a student record; the enrollment outlook reads only counts, and school events name no student');

-- The reviewed views that only read and write a log line or a refusal: the only ones that carry the reading mark. The API
-- runs them where a change is possible (they write the log), so the mark is what lets the superintendent read there.
-- A marked view is a wrapper that turns the mark on for the length of the call around its body, kept as _<name>_body.
create temp view sr_marked as
  select p.proname::text as name from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname not like '\_%'
     and p.prosrc like '%set_config(''k12.reading'', ''on'', true)%'
     and exists (select 1 from pg_proc b where b.pronamespace = p.pronamespace and b.proname = '_' || p.proname || '_body'
                   and b.proargtypes = p.proargtypes);
select t_ok(
  (select coalesce(array_agg(name order by name), '{}') from sr_marked)
  = array['athletic_team', 'attendance_follow_up_student', 'attendance_letter', 'attendance_packet', 'campus_absences', 'campus_fill_board', 'campus_grading_timeliness', 'campus_job_subs', 'campus_overview', 'campus_staff_list', 'class_gradebook', 'class_page', 'cyber_audit_run', 'cyber_overview', 'eligibility_watch', 'family_registration_status', 'form_answer', 'grading_desk', 'hr_subs', 'incident_detail', 'net_discovered_list', 'net_discovery_state', 'program_case_detail', 'quiz_attempt', 'quiz_results', 'restraint_detail', 'reveal_student_field', 'student_work', 'transfer_detail'],
  'Only the reviewed views that read and log carry the reading mark: '
  || (select coalesce(string_agg(name, ', ' order by name), 'none') from sr_marked));

-- The live database applies migrations as a role that is not a superuser, and Postgres lets only a superuser (or a
-- role a superuser has granted it to) attach a setting of the application's own (k12.anything) to a function. The test
-- databases run as a superuser and would let it through, so it is refused here: the mark above is carried by the
-- wrapper, never by "alter function ... set" (0224 failed to apply that way on 2026-12-13).
select t_ok(not exists (select 1 from pg_proc p, unnest(p.proconfig) c
                         where p.pronamespace = 'public'::regnamespace and split_part(c, '=', 1) like '%.%'),
  'No function carries a setting of the application''s own, which the live database would refuse to apply: '
  || coalesce((select string_agg(distinct p.proname || ' (' || split_part(c, '=', 1) || ')', ', ') from pg_proc p, unnest(p.proconfig) c
                where p.pronamespace = 'public'::regnamespace and split_part(c, '=', 1) like '%.%'), 'none'));

-- The body keeps what the view had: who may call it, and the wrapper keeps its place in the API
select t_ok(not exists (select 1 from pg_proc b where b.pronamespace = 'public'::regnamespace and b.proname ~ '^_.*_body$'
                          and (has_function_privilege('authenticated', b.oid, 'execute') or has_function_privilege('anon', b.oid, 'execute')))
            and (select bool_and(has_function_privilege('authenticated', p.oid, 'execute') and not has_function_privilege('anon', p.oid, 'execute')
                                 and p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app')
                   from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in (select name from sr_marked)),
  'A marked view is called as before by signed-in staff, and its body cannot be called around the wrapper');

-- A view that writes the audit log on a read that is allowed cannot be declared read-only: the API would run it in a
-- read-only transaction and the log line, and so the read, would fail.
select t_ok((select bool_and(provolatile = 'v') from pg_proc where pronamespace = 'public'::regnamespace
              and proname in ('class_gradebook', 'eligibility_watch', 'campus_grading_timeliness')),
  'The three views that log an allowed read are not declared read-only, so their log line can be written');

select id as sr_class from classes where status = 'active' order by id limit 1 \gset

-- ------------------------------------------------------------------ the superintendent, reading
begin read only;
set local role authenticated;
select set_config('request.jwt.claims', sr_claim('supt_business_office'), true);
select t_ok(current_level() = 5 and reads_all(), 'Signed in as the superintendent, in a read-only transaction: reads everything');
select t_ok((select count(*) from pay_runs) = sr_n('pay_runs') and (select count(*) from payroll_people) = sr_n('payroll_people')
            and (select count(*) from pay_run_lines) = sr_n('pay_run_lines') and (select count(*) from deposit_elections) = sr_n('deposit_elections'),
  'The superintendent reads payroll: runs, pay records, run lines and deposit elections');
select t_ok((select count(*) from tasks) = sr_n('tasks') and (select count(*) from audit_log) = sr_n('audit_log')
            and (select count(*) from requisitions) = sr_n('requisitions') and (select count(*) from purchase_orders) = sr_n('purchase_orders')
            and (select count(*) from work_orders) = sr_n('work_orders') and (select count(*) from invoices) = sr_n('invoices')
            and (select count(*) from classes) = sr_n('classes'),
  'The superintendent reads tasks, the audit log, substitute jobs, training records, work orders, invoices and classes');
select t_ok((select count(*) from notifications) < sr_n('notifications'), 'Another person''s notifications stay their own');
select t_ok(payroll_staff() and payroll_manager() and sr_can('technology.network.view')
            and sr_can('hr.sub.manage') and cardinality(campus_scope(current_person_id())) > 0,
  'The gates server functions ask let the superintendent read: payroll, Technology, HR and every campus');
-- Student records wait for the notice
select t_ok((select count(*) from students) = 0 and (select count(*) from guardians) = 0 and (select count(*) from grades) = 0
            and (select count(*) from class_enrollments) = 0 and (select count(*) from court_orders) = 0 and (select count(*) from submissions) = 0,
  'Before the notice is acknowledged the superintendent reads no student, guardian, grade, roster, court order or submission');
select t_ok(not sr_can('campus.students.view') and not sr_can('sis.discipline.manage')
            and not sr_can('learning.class.teach') and cardinality(student_campus_scope(current_person_id())) = 0
            and my_capabilities('student_records') <@ '["sis.outlook.manage", "sis.areas.adopt", "sis.events.manage"]'::jsonb and not reads_all('student') and not reads_all('health'),
  'Before the notice no student capability and no student campus opens for the superintendent; the enrollment outlook is counts, not students');
select t_ok((record_notice('student') ->> 'needs_ack')::boolean and record_notice('student') ->> 'text' like 'Pause and confirm:%'
            and record_notice('student') ->> 'law' is null and record_notice('student') ->> 'kind' = 'student education record'
            and record_notice('health') ->> 'kind' = 'health record' and record_notice('health') ->> 'text' like 'Pause and confirm:%'
            and record_notice('payroll') is null,
  'With no law entered by the district the notice names the kind of record and says "Pause and confirm"');
commit;

-- The same person where a change is possible: no wider than before
set role authenticated;
select set_config('request.jwt.claims', sr_claim('supt_business_office'), false);
select t_ok(not reading_only() and not reads_all(), 'A read-write transaction is not reading');
select t_ok((select count(*) from pay_runs) = 0 and (select count(*) from tasks where not on_task(id)) = 0
            and (select count(*) from tasks) < sr_n('tasks') and (select count(*) from students) = 0,
  'Where a change is possible the superintendent reads no payroll, no one else''s tasks and no student');
select t_ok(not payroll_staff() and not payroll_manager() and not sr_can('technology.network.manage')
            and not sr_can('sis.grades.manage') and cardinality(campus_scope(current_person_id())) = 0,
  'Where a change is possible no gate opens for the superintendent: nothing they could not do before can be done now');
select t_ok(t_allowed(campus_staff_list()) and t_allowed(hr_subs()) and t_allowed(net_discovery_state()) and t_allowed(cyber_overview())
            and campus_overview() is not null and t_allowed(campus_fill_board()) and t_allowed(campus_absences(current_date - 30, current_date + 30)),
  'The reviewed views that log still let the superintendent read: campus staff, who is out, the sub board, the sub pool, network discovery, cybersecurity');
select t_ok(not t_allowed(class_gradebook(:'sr_class')) and not t_allowed(eligibility_watch()) and not t_allowed(campus_grading_timeliness())
            and not t_allowed(family_registration_status()),
  'Before the notice the views that show students stay closed: gradebook, eligibility, grading timeliness, family registration');
begin;
select t_ok(t_allowed(hr_subs()) and t_allowed(cyber_overview()), 'In one transaction the superintendent reads two of those views');
select t_ok(not reading_only() and not reads_all() and coalesce(current_setting('k12.reading', true), '') <> 'on'
            and not payroll_staff() and (select count(*) from pay_runs) = 0,
  'The mark ends with the view: afterwards the same transaction is not reading, and no gate stays open');
commit;
select t_ok(not t_allowed(acknowledge_record_notice('payroll')), 'Only the two classes of protected record have a notice');
select t_ok(t_allowed(acknowledge_record_notice('student')), 'The superintendent acknowledges the student-record notice');
reset role;
select t_ok((select count(*) from record_notice_acks where person = 'd0000000-0000-0000-0000-0000000000f5' and class = 'student' and law is null) = 1
            and exists (select 1 from audit_log where actor = 'd0000000-0000-0000-0000-0000000000f5' and action = 'record_notice.acknowledge'
                          and outcome = 'Allowed' and detail like 'student:%'),
  'The acknowledgement is logged: who, which class, the law named (none yet), and in the audit log');

begin read only;
set local role authenticated;
select set_config('request.jwt.claims', sr_claim('supt_student_records'), true);
select t_ok(not (record_notice('student') ->> 'needs_ack')::boolean and (record_notice('health') ->> 'needs_ack')::boolean,
  'An acknowledgement covers its own class: the health notice still asks');
select t_ok((select count(*) from students) = sr_n('students') and (select count(*) from guardians) = sr_n('guardians')
            and (select count(*) from grades) = sr_n('grades') and (select count(*) from class_enrollments) = sr_n('class_enrollments')
            and (select count(*) from court_orders) = sr_n('court_orders') and (select count(*) from submissions) = sr_n('submissions'),
  'After the notice the superintendent reads students, guardians, grades, rosters, court orders and submissions');
select t_ok(sr_can('campus.students.view') and sr_can('sis.programs.view')
            and cardinality(student_campus_scope(current_person_id())) > 0 and jsonb_array_length(my_capabilities('student_records')) > 5,
  'After the notice the student gates open for reading');
commit;

-- Reading one protected record through a function that logs the read
select id as sr_case_id from program_cases order by id limit 1 \gset
set role authenticated;
select set_config('request.jwt.claims', sr_claim('supt_student_records'), false);
create temp table sr_case as select program_case_detail(:'sr_case_id') as j;
create temp table sr_views as select class_gradebook(:'sr_class') g, eligibility_watch() e, campus_grading_timeliness() t, family_registration_status() f;
reset role;
select t_ok((select t_allowed(g) and g ->> 'viewer' = 'campus' and t_allowed(e) and t_allowed(t) and t_allowed(f) and jsonb_array_length(f -> 'families') > 0 from sr_views),
  'After the notice the superintendent opens a gradebook as a campus leader does, and the eligibility, grading timeliness and family registration views');
select t_ok((select count(distinct action) from audit_log where actor = 'd0000000-0000-0000-0000-0000000000f5' and outcome = 'Allowed'
              and action in ('learning.gradebook.view', 'learning.eligibility.view', 'learning.campus.timeliness')) = 3,
  'Each of those reads is written to the audit log');
select t_ok((select j is not null and coalesce((j ->> 'allowed')::boolean, true) from sr_case),
  'The superintendent opens a special-program case after the notice: ' || coalesce((select left(j::text, 120) from sr_case), 'null'));
select t_ok(exists (select 1 from sensitive_access_log where person = 'd0000000-0000-0000-0000-0000000000f5'),
  'Opening the case wrote the access log, as it does for anyone');

-- A person can be denied one capability, and that still wins
set role k12_app;
insert into person_capabilities (person_id, capability, effect, reason, granted_by)
  values ('d0000000-0000-0000-0000-0000000000f5', 'sis.export', 'deny', 'test', 'd0000000-0000-0000-0000-000000000001');
reset role;
begin read only;
set local role authenticated;
select set_config('request.jwt.claims', sr_claim('supt_student_records'), true);
select t_ok(not sr_can('sis.export') and sr_can('sis.reveal'),
  'A capability denied to the person stays denied');
commit;

-- When the district names the law, the notice names it and asks again
set role k12_app;
update settings set value = to_jsonb('District policy FL (test wording)'::text) where key = 'record_notice_law_student';
reset role;
begin read only;
set local role authenticated;
select set_config('request.jwt.claims', sr_claim('supt_student_records'), true);
select t_ok((record_notice('student') ->> 'needs_ack')::boolean and record_notice('student') ->> 'law' = 'District policy FL (test wording)'
            and record_notice('student') ->> 'text' like '%District policy FL (test wording)%' and record_notice('student') ->> 'text' not like 'Pause%'
            and (select count(*) from students) = 0,
  'Once the district names the law the notice names it, and an acknowledgement of the old wording no longer opens a record');
commit;

-- ------------------------------------------------------------------ everyone else is as they were
begin read only;
set local role authenticated;
select set_config('request.jwt.claims', sr_claim('wo_tech'), true);
select t_ok(not reads_all() and (select count(*) from pay_runs) = 0 and (select count(*) from students) = 0 and (select count(*) from audit_log) = 0
            and not payroll_staff() and not sr_can('technology.network.view'),
  'A maintenance technician reads no more in a read-only transaction than before');
select t_ok((record_notice('student') ->> 'needs_ack')::boolean, 'Staff are shown the notice too');
select set_config('request.jwt.claims', sr_claim('bo_finance_chief'), true);
select t_ok(not reads_all() and (select count(*) from students) = 0 and (select count(*) from tasks) < sr_n('tasks'),
  'A chief is not the superintendent: level 4 reads what the chief''s departments read');
select set_config('request.jwt.claims', sr_claim('core'), true);
select t_ok(not reads_all() and (select count(*) from pay_runs) = 0 and (select count(*) from students) = 0
            and not (record_notice('student') ->> 'needs_ack')::boolean,
  'The System Architect still reads no records, and is not asked to acknowledge a notice for records they cannot open');
commit;
set role authenticated;
select set_config('request.jwt.claims', sr_claim('core'), false);
select t_ok(not t_allowed(acknowledge_record_notice('student')), 'The System Architect cannot acknowledge the notice');
select set_config('request.jwt.claims', sr_claim('wo_tech'), false);
select t_ok(t_allowed(acknowledge_record_notice('student')), 'A staff member acknowledges the notice');
select t_ok((select count(*) from record_notice_acks) = 1, 'and reads only their own acknowledgement, not the superintendent''s');
select t_ok(not t_allowed(hr_subs()) and not t_allowed(campus_staff_list()) and campus_overview() is null and not t_allowed(net_discovery_state())
            and not t_allowed(class_gradebook(:'sr_class')) and not t_allowed(eligibility_watch()),
  'The reading mark opens nothing for anyone else: the technician is still turned away by every one of those views');
reset role;
begin read only;
set local role authenticated;
select set_config('request.jwt.claims', sr_claim('wo_tech'), true);
select t_ok(not (record_notice('student') ->> 'needs_ack')::boolean and (select count(*) from students) = 0
            and not sr_can('campus.students.view'),
  'Acknowledging the notice opens nothing by itself: the technician still reads no student');
commit;

-- ------------------------------------------------------------------ the Transportation map's history (0239), in the demo
begin;
select set_config('request.jwt.claims', sr_claim('transportation_specialist'), true);
select tr_map() as trm \gset
select set_config('request.jwt.claims', sr_claim('supt_transportation'), true);
select tr_map() as trs \gset
select t_ok((:'trm'::jsonb ->> 'sample')::boolean and jsonb_array_length(:'trm'::jsonb -> 'stops') = 9 and (:'trm'::jsonb ->> 'stops_without_point')::int = 0
            and (select count(*) from jsonb_array_elements(:'trm'::jsonb -> 'history') h where h ->> 'label' like 'Added Sample %') = 9
            and (select count(*) from jsonb_array_elements(:'trm'::jsonb -> 'history') h where h ->> 'label' like 'Moved Sample %' and (h ->> 'can_undo')::boolean) = 1
            and :'trm'::jsonb #>> '{history,0,label}' like 'Moved Sample %'
            and not exists (select 1 from jsonb_array_elements(:'trm'::jsonb -> 'history') h where h ->> 'by' is distinct from 'Sam Whitfield')
            and not exists (select 1 from tr_versions where person is null),
  'In the demo the map''s history reads as the routing specialist''s work: nine sample stops added and one moved, newest first, each with a name on it');
select t_ok(jsonb_array_length(:'trs'::jsonb -> 'history') = 10 and not (:'trs'::jsonb ->> 'can_route')::boolean
            and not exists (select 1 from jsonb_array_elements(:'trs'::jsonb -> 'history') h where (h ->> 'can_undo')::boolean),
  'The superintendent reads the map and its history, and is offered no undo');
commit;

-- ------------------------------------------------------------------ distance and eligibility (0240), in the demo
-- The made-up map is one map: every home, the campus landmarks and the sample hazardous area agree, so no check card in
-- the demo opens on a record that argues with its own estimate.
begin;
select set_config('request.jwt.claims', sr_claim('transportation_specialist'), true);
select tr_hazards() as hz \gset
select t_ok((:'hz'::jsonb ->> 'sample')::boolean and jsonb_array_length(:'hz'::jsonb -> 'policies') = 1 and :'hz'::jsonb #>> '{policies,0,state}' = 'Confirmed'
            and :'hz'::jsonb #>> '{policies,0,confirmed_by}' = 'Lena Okafor' and :'hz'::jsonb #>> '{policies,0,recorded_by}' = 'Sam Whitfield'
            and jsonb_array_length(:'hz'::jsonb -> 'areas') = 1 and (:'hz'::jsonb #>> '{areas,0,counts}')::boolean and (:'hz'::jsonb #>> '{areas,0,riders}')::int = 7
            and (:'hz'::jsonb ->> 'to_review')::int = 0
            and (select count(*) from jsonb_array_elements(:'hz'::jsonb -> 'campuses') c where c ->> 'source' = 'Transportation' and c ->> 'landmark' like '%made up for the demo%') = 3,
  'In the demo one sample policy is entered by the specialist and confirmed by the director, its one area counts for seven riders, and each campus has a made-up landmark to measure to');
create temp table sr_cards on commit drop as
  select r ->> 'id' as rider, tr_eligibility_check((r ->> 'id')::uuid) as card from jsonb_array_elements(tr_riders() -> 'riders') r;
select t_ok((select count(*) from sr_cards) = 70 and not exists (select 1 from sr_cards where card is null or card -> 'estimate' = 'null'::jsonb)
            and not exists (select 1 from sr_cards, jsonb_array_elements(card -> 'checks') c where c ->> 'name' = 'Record and estimate' and c -> 'ok' is distinct from 'true'::jsonb)
            and not exists (select 1 from sr_cards, jsonb_array_elements(card -> 'checks') c where c -> 'ok' = 'false'::jsonb)
            and (select count(*) from sr_cards where card #>> '{record,category}' = 'Hazardous area' and card #>> '{record,area,name}' = 'Sample Depot Street crossing'
                   and exists (select 1 from jsonb_array_elements(card -> 'checks') c where c ->> 'name' = 'Home point and the area' and c -> 'ok' = 'true'::jsonb)
                   and not card ? 'inside' and (card #>> '{record,distance}')::numeric < 2) = 7
            and not exists (select 1 from sr_cards where card #>> '{record,category}' = 'Two or more miles' and (card #>> '{record,distance}')::numeric < 2)
            and not exists (select 1 from sr_cards where card::text ~ '-9[67]\.[0-9]{2,}'),
  'Every demo rider''s check card has an estimate that agrees with the distance on record, the seven hazardous-area riders live inside the sample area, and no card carries a point');
select set_config('request.jwt.claims', sr_claim('transportation_director'), true);
select t_ok((tr_overview() ->> 'runs_over')::int = 2
            and (select description from demo_personas where key = 'transportation_director') ilike '%two runs have more riders than seats%',
  'The director''s login hint counts the runs with more riders than seats the way the overview does');
select t_ok((tr_confirm_eligibility((select rider::uuid from sr_cards where card #>> '{record,category}' = 'Hazardous area' order by rider limit 1)) ->> 'allowed')::boolean,
  'The director confirms a sample hazardous-area rider: a measured distance under two miles, an area in a confirmed policy, recorded by someone else');
select set_config('request.jwt.claims', sr_claim('supt_transportation'), true);
select t_ok(not (tr_hazards() ->> 'can_write')::boolean and not (tr_hazards() ->> 'can_confirm')::boolean and jsonb_array_length(tr_hazards() -> 'areas') = 1
            and tr_eligibility_check((select rider::uuid from sr_cards limit 1)) is null,
  'The superintendent reads the areas and policies, changes nothing, and is handed no rider''s check card');
rollback;

-- ------------------------------------------------------------------ the part a person plays in a stack
create temp table sr_parts (persona text, stack text, parts jsonb);
grant all on sr_parts to authenticated;
set role authenticated;
do $$
declare p record;
begin
  for p in select * from (values ('wo_tech', 'work_orders'), ('wo_director', 'work_orders'), ('wo_chief', 'work_orders'), ('wo_chief', 'projects'),
                                 ('pur_requester', 'business_office'), ('bo_ap_clerk', 'business_office'), ('bo_ap_manager', 'business_office'),
                                 ('pur_buyer', 'business_office'), ('bo_finance_chief', 'business_office'), ('wo_director', 'business_office'),
                                 ('supt_work_orders', 'work_orders'), ('supt_work_orders', 'governance'), ('core', 'work_orders'),
                                 ('fr_coordinator', 'facility_rentals'), ('wo_tech', 'no_such_stack'), ('pir_counsel', 'public_information'),
                                 ('pir_department', 'public_information'), ('bo_finance_chief', 'governance'), ('pio', 'public_information'),
                                 ('fr_renter', 'facility_rentals')) v(persona, stack) loop
    perform set_config('request.jwt.claims', sr_claim(p.persona), false);
    insert into sr_parts values (p.persona, p.stack, stack_parts(p.stack));
  end loop;
end $$;
reset role;
create or replace function sr_p(p_persona text, p_stack text) returns jsonb language sql as $$
  select parts from sr_parts where persona = p_persona and stack = p_stack $$;
create or replace function sr_pt(p_persona text, p_stack text) returns text language sql as $$ select sr_p(p_persona, p_stack)::text $$;
select t_ok(sr_p('wo_tech', 'work_orders') = '["staff", "work:maintenance"]', 'A technician is staff of the Work Order Stack: ' || sr_pt('wo_tech', 'work_orders'));
select t_ok(sr_p('wo_director', 'work_orders') = '["head", "manager", "staff", "work:maintenance"]', 'The Director of Maintenance heads it: ' || sr_pt('wo_director', 'work_orders'));
select t_ok(sr_p('wo_chief', 'work_orders') ?& array['chief', 'head', 'manager', 'staff'] and sr_p('wo_chief', 'projects') ? 'chief',
  'The chief over Maintenance and Construction plays every part there: ' || sr_pt('wo_chief', 'work_orders'));
select t_ok(sr_p('pur_requester', 'business_office') = '["work:maintenance"]' and sr_p('wo_director', 'business_office') = '["work:maintenance"]'
            and sr_p('wo_tech', 'no_such_stack') = '["work:maintenance"]',
  'A requester from another department plays no part in Business and Finance; the office they work in is still named, so a stack can show its screens to a neighbouring office: '
  || sr_pt('pur_requester', 'business_office'));
select t_ok(sr_p('bo_ap_clerk', 'business_office') = '["staff", "work:accounts_payable"]'
            and sr_p('bo_ap_manager', 'business_office') = '["manager", "staff", "work:accounts_payable"]'
            and sr_p('pur_buyer', 'business_office') = '["staff", "work:purchasing"]',
  'Business and Finance tells its offices apart: ' || sr_pt('bo_ap_clerk', 'business_office') || ' ' || sr_pt('pur_buyer', 'business_office'));
select t_ok(sr_p('bo_finance_chief', 'business_office') ?& array['chief', 'work:accounts_payable', 'work:purchasing', 'work:payroll'],
  'The finance chief plays every office''s part: ' || sr_pt('bo_finance_chief', 'business_office'));
select t_ok(sr_p('supt_work_orders', 'work_orders') = '["reader"]' and sr_p('supt_work_orders', 'governance') = '["reader"]',
  'The superintendent is a reader in every stack');
select t_ok(sr_p('core', 'work_orders') = '[]' and sr_p('fr_coordinator', 'facility_rentals') = '["staff", "work:facility_rentals"]',
  'The System Architect plays no part in a stack of records');
select t_ok(sr_p('fr_renter', 'facility_rentals') = '[]', 'An outside renter plays no staff part: ' || sr_pt('fr_renter', 'facility_rentals'));
select t_ok(sr_p('pir_counsel', 'public_information') = '["counsel"]' and not sr_p('pio', 'public_information') ? 'counsel'
            and sr_p('pir_department', 'public_information') = '["work:human_resources"]',
  'District counsel is named as counsel, and a department head answering a records request is named by their own office: '
  || sr_pt('pir_counsel', 'public_information') || ' ' || sr_pt('pir_department', 'public_information'));
select t_ok(sr_p('bo_finance_chief', 'governance') ? 'cabinet' and not sr_p('bo_finance_chief', 'governance') ? 'staff'
            and not sr_p('wo_director', 'work_orders') ? 'cabinet' and not sr_p('supt_work_orders', 'governance') ? 'cabinet',
  'A chief is cabinet in a stack that is not theirs, and nobody below a chief is: ' || sr_pt('bo_finance_chief', 'governance'));

-- ------------------------------------------------------------------ the mark itself, on a throwaway view
reset role;
create function sr_probe(p_fail boolean default false, p_note text default 'x') returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if p_fail then raise exception 'probe failed'; end if;
  return jsonb_build_object('reading', reading_only(), 'note', p_note);
end $$;
select _mark_reading('sr_probe(boolean, text)');
select t_ok((sr_probe() ->> 'reading')::boolean and sr_probe(p_note => 'named') ->> 'note' = 'named' and not reading_only(),
  'Inside a marked view the transaction counts as reading, its arguments and their defaults are kept, and the mark is off again after it');
do $$ begin perform sr_probe(true); exception when others then null; end $$;
select t_ok(not reading_only() and coalesce(current_setting('k12.reading', true), '') <> 'on',
  'A marked view that fails leaves no mark behind');
select set_config('k12.reading', 'on', false);
select t_ok((sr_probe() ->> 'reading')::boolean and current_setting('k12.reading', true) = 'on',
  'A marked view called from inside another leaves the outer mark as it found it');
select set_config('k12.reading', '', false);
select _mark_reading('sr_probe(boolean, text)');
select t_ok((select count(*) from pg_proc where proname = '_sr_probe_body') = 1 and (sr_probe() ->> 'reading')::boolean
            and (select prosrc like '%probe failed%' from pg_proc where proname = '_sr_probe_body'),
  'Marking a view twice changes nothing: its body is still the view''s own');
create function sr_rows() returns setof int language sql as $$ select 1 $$;
do $$ declare refused boolean := false; begin
  begin perform _mark_reading('sr_rows()'); exception when others then refused := true; end;
  perform t_ok(refused, 'A view that returns rows is refused by the mark instead of being wrapped wrongly');
end $$;
