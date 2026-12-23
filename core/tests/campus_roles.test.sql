-- Campus roles (0351): a brand new district loads its campuses and its teachers from the files, a teacher signs in and
-- opens a class, and the principal staffs the school. Everything here goes through what a browser can call.
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('10000000-0000-0000-0000-0000000000a1', 'gina@smalltown-isd.example', now(), false),
  ('10000000-0000-0000-0000-0000000000a2', 'other@elsewhere.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"10000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Gina Ortiz"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.pid(p_mail text) returns uuid language sql as $$ select id from people where email = p_mail $$;
set role authenticated;
select set_config('k12.org', '', false);

-- ===== A new district =====
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(t_allowed(create_organization('Smalltown ISD', '{campus,hr,learning,student_records}', true)), 'A district signs up with the campus stacks');
select t_ok(pg_temp.hat('Director'), 'The owner puts on the Director hat, which enters records');
select t_ok(pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"},{"kind":"location","key":"SHS","name":"Smalltown High"},{"kind":"location","key":"YARD","name":"Bus yard"}]') = 'Committed', 'and loads the places');
select t_ok(pg_temp.hat('System Architect'), 'then the System Architect hat');

-- ===== Campuses in the org chart =====
select t_ok(pg_temp.loaded('org_units', '[{"id":"campus_nes","name":"Northside Elementary","kind":"campus","reports_to":"cao","location_key":"NES"}]') = 'Committed', 'A campus loads from the org chart file');
select t_ok(save_org_unit('shs', 'Smalltown High', 'campus', 'cao', null, 'shs') ->> 'id' = 'campus_shs', 'and from the form, which gives its id the front every screen looks for');
select t_ok((select count(*) = 2 from org_units where kind = 'campus' and location is not null), 'Each campus is tied to its place');
select t_ok(save_org_unit('campus_x', 'X', 'campus', 'cao') ->> 'reason' like 'Choose the campus''s location%', 'A campus without a place is refused');
select t_ok(save_org_unit('campus_x', 'X', 'campus', 'cao', null, 'NOPE') ->> 'reason' like 'No location NOPE%', 'or with one that isn''t there');
select t_ok(save_org_unit('campus_x', 'X', 'campus', 'cao', null, 'NES') ->> 'reason' like '%already in the org chart%', 'or a place that is already a campus');
select t_ok(save_org_unit('campus_x', 'X', 'campus', 'human_resources', null, 'YARD') ->> 'reason' = 'A campus reports to a chief (or the superintendent).', 'A campus reports to a chief');
select t_ok(save_org_unit('campus_nes', 'Northside', 'department', 'cao') ->> 'reason' like '%is a campus%', 'A campus is not turned into a department');
select t_ok(t_allowed(save_org_unit('campus_nes', 'Northside Elementary School', 'campus', 'cao')), 'A campus is renamed');
select t_ok((select location is not null from org_units where id = 'campus_nes'), 'Renaming a campus keeps its place');

-- ===== The staff file =====
select t_ok(pg_temp.loaded('roles', '[{"title":"Reading Specialist","base_role":"Teacher"},{"title":"Registrar","base_role":"Specialist"},{"title":"Grade 3 Teacher","base_role":"Teacher"}]') = 'Committed', 'The district''s own campus titles load');
select t_ok(pg_temp.loaded('people', '[
  {"email":"pat@smalltown-isd.example","full_name":"Pat Moss","level":"3","employee_id":"S1","department":"campus_nes","job_title":"Principal"},
  {"email":"tia@smalltown-isd.example","full_name":"Tia Bell","level":"1","employee_id":"S2","department":"NES","job_title":"Grade 3 Teacher","supervisor_email":"pat@smalltown-isd.example"},
  {"email":"tia@smalltown-isd.example","full_name":"Tia Bell","level":"1","employee_id":"S2","department":"SHS","job_title":"Reading Specialist"},
  {"email":"ann@smalltown-isd.example","full_name":"Ann Cole","level":"1","employee_id":"S3"},
  {"email":"rex@smalltown-isd.example","full_name":"Rex Hall","level":"1","employee_id":"S4"}]') = 'Committed', 'Staff load with a role at a campus, by its id or its key, and one teacher works at two');
select t_ok((select array_agg(department_id order by department_id) = '{campus_nes,campus_shs}' from role_assignments where person_id = pg_temp.pid('tia@smalltown-isd.example')), 'She holds a role at both');
select t_ok((select head_person = pg_temp.pid('pat@smalltown-isd.example') from org_units where id = 'campus_nes') and (select head_person is null from org_units where id = 'campus_shs'), 'The principal becomes the campus''s head');
select t_ok(pg_temp.loaded('people', '[{"email":"ann@smalltown-isd.example","full_name":"Ann Cole","level":"1","department":"ELM","job_title":"Teacher"}]') like '%No department or campus called ELM%', 'A campus that isn''t there is said by name');
select t_ok(pg_temp.loaded('people', '[{"email":"ann@smalltown-isd.example","full_name":"Ann Cole","level":"1","department":"NES","job_title":"Director"}]') like '%department title%', 'A department title is refused at a campus');

-- ===== The principal signs in and staffs the school =====
reset role;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('10000000-0000-0000-0000-0000000000b1', 'pat@smalltown-isd.example', now(), false), ('10000000-0000-0000-0000-0000000000b2', 'tia@smalltown-isd.example', now(), false);
set role authenticated;
select pg_temp.in_('b1', 'pat@smalltown-isd.example');
select campus_app_access() as ca \gset
select t_ok((:'ca'::jsonb ->> 'can_add')::boolean and :'ca'::jsonb ->> 'department' = 'campus_nes', 'The principal can add someone to the team');
select t_ok(:'ca'::jsonb -> 'roles' @> '[{"name":"Teacher"},{"name":"Grade 3 Teacher"},{"name":"Registrar"},{"name":"Assistant Principal"}]'
  and not :'ca'::jsonb -> 'roles' @> '[{"name":"Director"}]' and not :'ca'::jsonb -> 'roles' @> '[{"name":"Principal"}]', 'and is offered only the titles they may give');
select id as ann from jsonb_to_recordset(:'ca'::jsonb -> 'candidates') x(id uuid, name text) where name = 'Ann Cole' \gset
select t_ok(t_allowed(staff_department(:'ann', 'campus_nes', 'Teacher')), 'A teacher is added');
select t_ok(not t_allowed(staff_department(:'ann', 'campus_nes', 'Principal')), 'not another principal');
select t_ok(not t_allowed(staff_department(:'ann', 'campus_shs', 'Teacher')), 'nor anyone at another campus');
select t_ok(not t_allowed(staff_department(pg_temp.pid('pat@smalltown-isd.example'), 'campus_nes', 'Teacher')), 'nor their own role');
select t_ok(not t_allowed(end_staff_role(pg_temp.pid('pat@smalltown-isd.example'), 'campus_nes')), 'and cannot end it');
select t_ok(jsonb_array_length(campus_app_access() -> 'team') = 2, 'The team shows both teachers');

-- ===== Classes follow =====
select pg_temp.in_('a1', 'gina@smalltown-isd.example'); select t_ok(pg_temp.hat('Director'), 'The Director hat loads the school year');
select t_ok(pg_temp.loaded('academic_sessions', '[{"name":"2026-27","kind":"school_year","starts_on":"2026-08-12","ends_on":"2027-05-27"}]') = 'Committed', 'the year');
select t_ok(pg_temp.loaded('courses', '[{"course_code":"MATH3","title":"Math, Grade 3","subject":"Mathematics","grade_levels":"3"}]') = 'Committed', 'and a course');
select pg_temp.in_('b1', 'pat@smalltown-isd.example');
select t_ok(pg_temp.loaded('classes', '[{"course_code":"MATH3","campus_key":"NES","term":"2026-27","teacher_email":"tia@smalltown-isd.example"}]') = 'Committed', 'The principal loads the master schedule');
select t_ok(pg_temp.loaded('classes', '[{"course_code":"MATH3","campus_key":"SHS","term":"2026-27","teacher_email":"tia@smalltown-isd.example"}]') like '%Only schedulers at this campus%', 'for their own campus only');
select pg_temp.in_('b2', 'tia@smalltown-isd.example');
select t_ok(whoami() -> 'apps' ? 'campus' and jsonb_array_length(my_classes() -> 'teaching') = 1, 'The teacher signs in for the first time and finds her class');

-- ===== Ending a role =====
select t_ok(not t_allowed(end_staff_role(:'ann', 'campus_nes')), 'A teacher ends nobody''s role');
select pg_temp.in_('b1', 'pat@smalltown-isd.example');
select id as tia from people where email = 'tia@smalltown-isd.example' \gset
select end_staff_role(:'tia', 'campus_nes') as er \gset
select t_ok(t_allowed(:'er'::jsonb) and :'er'::jsonb ->> 'note' = 'They are still on 1 class at Northside Elementary School. Change that in the schedule.', 'The principal ends a role, and is told of the class still in her name');
select t_ok(end_staff_role(:'tia', 'campus_nes') ->> 'reason' = 'They hold no role there.', 'It ends once');
select t_ok(jsonb_array_length(campus_app_access() -> 'team') = 1, 'She is off the team today');
select t_ok(t_allowed(staff_department(:'tia', 'campus_nes', 'Teacher')), 'She can be put back');
select t_ok(jsonb_array_length(campus_app_access() -> 'team') = 2, 'the same day');
select pg_temp.in_('a1', 'gina@smalltown-isd.example'); select t_ok(pg_temp.hat('System Architect'), 'The System Architect');
select t_ok(t_allowed(staff_department(pg_temp.pid('rex@smalltown-isd.example'), 'campus_nes', 'Principal')), 'names a second principal');
select t_ok((select head_person = pg_temp.pid('pat@smalltown-isd.example') from org_units where id = 'campus_nes'),
  'The first still leads');
select t_ok(t_allowed(end_staff_role(pg_temp.pid('pat@smalltown-isd.example'), 'campus_nes')), 'The first one''s role ends');
select t_ok((select head_person = pg_temp.pid('rex@smalltown-isd.example') from org_units where id = 'campus_nes'),
  'and the other leads');
select t_ok(t_allowed(assign_department_to_chief('campus_nes', 'coo')), 'A campus moves');
select t_ok((select reports_to = 'coo' from org_units where id = 'campus_nes'), 'between chiefs');

-- ===== Someone who left (0350) =====
reset role;
insert into staff_departures (org_id, person, last_day, ends_at, status) select org_id, id, current_date - 3, now() - interval '2 days', 'Ended' from people where email = 'ann@smalltown-isd.example';
set role authenticated;
select t_ok(staff_department(pg_temp.pid('ann@smalltown-isd.example'), 'campus_nes', 'Teacher') ->> 'reason' like 'Their access ended%', 'No role is given to someone who left');

-- ===== The wall =====
select pg_temp.in_('a2', 'other@elsewhere.example');
select t_ok(t_allowed(create_organization('Elsewhere ISD', '{campus,hr}', true)), 'Another district');
select t_ok(not t_allowed(staff_department(:'tia', 'campus_nes', 'Teacher')) and not t_allowed(end_staff_role(:'tia', 'campus_nes')) and not t_allowed(save_org_unit('campus_y', 'Y', 'campus', 'cao', null, 'NES')),
  'reaches neither these campuses, these people nor these places');
