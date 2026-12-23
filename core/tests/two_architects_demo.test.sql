-- Two System Architects at all times, and the superintendent behind them (0354).
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_architects.sql
\i supabase/seed/demo_architects.sql
-- p_s is the device: each has its own session
create function pg_temp.in_(p_n text, p_mail text, p_s text default 's1') returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', '40000000-0000-0000-0000-0000000000' || p_n, 'is_anonymous', false, 'session_id', p_s, 'aal', 'aal2',
    'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)),
    'app_metadata', jsonb_build_object('provider', 'google'), 'email', p_mail, 'user_metadata', jsonb_build_object('full_name', initcap(split_part(p_mail, '@', 1)) || ' Ortiz'))::text, false) $$;
create function pg_temp.pid(p_mail text) returns uuid language sql security definer as $$ select id from people where email = p_mail $$;
create function pg_temp.rec(p_mail text) returns uuid language sql security definer as $$ select id from people where belongs_to = (select id from people where email = p_mail) $$;
create function pg_temp.dir() returns uuid language sql security definer as $$ select id from people where full_name = 'Gina Ortiz (Director)' $$;
create function pg_temp.no(p_a text, p_d text) returns text language sql security definer as $$ select check_authority(current_person_id(), p_a, p_d) $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.fast(p_sql text) returns void language plpgsql security definer as $$ begin execute p_sql; end $$;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('40000000-0000-0000-0000-0000000000a1', 'gina@smalltown-isd.example', now(), false), ('40000000-0000-0000-0000-0000000000a2', 'hal@smalltown-isd.example', now(), false),
  ('40000000-0000-0000-0000-0000000000a3', 'sue@smalltown-isd.example', now(), false), ('40000000-0000-0000-0000-0000000000a4', 'tia@smalltown-isd.example', now(), false),
  ('40000000-0000-0000-0000-0000000000a5', 'hra@smalltown-isd.example', now(), false);
set role authenticated;
select set_config('k12.org', '', false);

-- ===== A new district starts with one =====
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(t_allowed(create_organization('Smalltown ISD', '{hr,technology,student_records}', true)), 'A district signs up with one System Architect');
select t_ok(current_level() = 6 and architects_overview() ->> 'have' = '1' and architects_overview() ->> 'least' = '2', 'Core says it has one of two');
select t_ok(pg_temp.said(save_person('gina@smalltown-isd.example', 'Gina Ortiz', 1)) like 'You can''t lower or turn off your own%', 'who can''t step down alone');
select t_ok(t_allowed(save_person('sue@smalltown-isd.example', 'Sue Park', 5, 'Superintendent')), 'The superintendent is loaded');
select t_ok(t_allowed(save_person('tia@smalltown-isd.example', 'Tia Bell', 1, 'Network technician')) and t_allowed(save_person('hra@smalltown-isd.example', 'Hra Diaz', 3, 'Director of Human Resources')), 'and two staff');
select t_ok(t_allowed(staff_department(pg_temp.pid('hra@smalltown-isd.example'), 'human_resources', 'Director')), 'one of them in Human Resources');
select t_ok(pg_temp.said(save_person('tia@smalltown-isd.example', 'Tia Bell', 6)) like 'They have a staff record. Name them%', 'The staff form doesn''t turn a staff record into a System Architect''s');
select t_ok(pg_temp.said(name_architect('sue@smalltown-isd.example')) like 'The superintendent is already the backup%', 'The superintendent is the third person, not the second');
select t_ok(pg_temp.said(name_architect('new@smalltown-isd.example')) like '%Enter their name too%', 'Someone new needs a name');
select t_ok((name_architect('tia@smalltown-isd.example') ->> 'have')::int = 2, 'Someone on staff is named, and there are two');
select t_ok(pg_temp.said(name_architect('tia@smalltown-isd.example')) like '%already a System Architect.', 'once');
select t_ok((select level = 1 and title = 'Network technician' from people where email = 'tia@smalltown-isd.example'), 'They keep their staff record');

-- ===== Someone on staff steps in =====
select pg_temp.in_('a4', 'tia@smalltown-isd.example');
select t_ok(current_level() = 1 and (my_architect() ->> 'may')::boolean and my_architect() ->> 'kind' = 'Named', 'They sign in as themselves, and Settings offers the rest');
select t_ok(whoami() -> 'architect_until' = 'null'::jsonb, 'Nothing has changed until they ask');
select t_ok(t_allowed(start_architect()), 'They step in');
select t_ok(current_level() = 6 and (my_architect() ->> 'on')::boolean and whoami() ->> 'architect_until' is not null, 'They are the System Architect');
select pg_temp.in_('a4', 'tia@smalltown-isd.example', 's2');
select t_ok(current_level() = 1, 'Their phone is still their own');
select pg_temp.in_('a4', 'tia@smalltown-isd.example');
select t_ok(pg_temp.said(end_architect((select id from people where level = 6 and email = 'gina@smalltown-isd.example'))) like 'A district keeps at least two%', 'Neither can end the other while there are two');
select t_ok(pg_temp.said(save_person('gina@smalltown-isd.example', 'Gina Ortiz', 6, null, null, false)) like 'A district keeps at least two%', 'by the staff form either');
select t_ok(pg_temp.said(save_person('gina@smalltown-isd.example', 'Gina Ortiz', 3)) like 'A district keeps at least two%', 'or by lowering their level');
select t_ok(pg_temp.said(end_architect(pg_temp.rec('tia@smalltown-isd.example'))) like 'You can''t end your own%', 'and no one ends their own');
select t_ok(pg_temp.said(save_person('tia@smalltown-isd.example', 'Tia Bell', 5)) like 'This is your own staff record%', 'They can''t raise their own level');
select t_ok(pg_temp.said(staff_department(pg_temp.pid('tia@smalltown-isd.example'), 'human_resources', 'Director')) = 'You can''t assign yourself a role.', 'or give themselves a role');
select t_ok(pg_temp.said(assign_role(pg_temp.pid('tia@smalltown-isd.example'), 'human_resources', 'Director')) = 'You can''t assign yourself a role.', 'by any door');
select t_ok(pg_temp.said(save_org_unit('cto', 'Chief Technology Officer', 'chief', 'supt', 'tia@smalltown-isd.example')) like 'You can''t put yourself at the head%', 'or an office');
select t_ok(pg_temp.said(save_approval_rule('people.leave.approve', null, 'tia@smalltown-isd.example')) like 'You can''t name yourself an approver%', 'or an approval');
select t_ok((name_architect('hal@smalltown-isd.example', 'Hal Reed') ->> 'have')::int = 3, 'A third is named by email alone');
select t_ok(end_architect((select id from people where email = 'gina@smalltown-isd.example')) ->> 'have' = '2', 'Then one can go, and two are left');
select t_allowed(stop_architect()) as did \gset
select t_ok(:'did'::boolean and current_level() = 1, 'They step back out');
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(coalesce(current_level(), 0) <> 6, 'The one who went is no longer a System Architect');
select pg_temp.in_('a2', 'hal@smalltown-isd.example');
select t_ok(current_level() = 6, 'The one named by email is, at their first sign-in');

-- ===== The superintendent, as the backup =====
select pg_temp.in_('a3', 'sue@smalltown-isd.example');
select t_ok(current_level() = 5 and my_architect() ->> 'kind' = 'Backup', 'The superintendent finds it in Settings');
select t_ok(pg_temp.said(start_architect('  ')) like 'Say why%', 'and says why');
select t_ok(start_architect('Both are out and a principal is locked out') ->> 'until_text' is not null, 'The superintendent steps in');
select t_ok(current_level() = 6 and not coalesce(reads_all(), false), 'as the System Architect, and no longer as someone who reads everything');
select t_ok(coalesce(jsonb_array_length(student_roster()), 0) = 0 and (select count(*) from students) = 0, 'No student record is open');
select t_ok(pg_temp.no('finance.invoice.approve', 'accounts_payable') like '%can''t approve district actions.', 'Nothing can be approved');
select t_ok(architects_overview() ->> 'have' = '2' and jsonb_array_length(architects_overview() -> 'used') = 1, 'The backup isn''t counted as one of the two, and its use is listed');
select pg_temp.in_('a3', 'sue@smalltown-isd.example', 's9');
select t_ok(current_level() = 5, 'Another device stays the superintendent''s');
reset role;
select t_ok((select count(*) from notifications n join people p on p.id = n.person where n.topic = 'core.architect_backup' and p.email in ('hal@smalltown-isd.example', 'tia@smalltown-isd.example')) = 2, 'Both System Architects were told, at the record they read');
select t_ok(exists (select 1 from audit_log where action = 'core.architect.start' and detail like '%principal is locked out%' and actor = pg_temp.pid('sue@smalltown-isd.example')), 'It is in the audit log under the superintendent''s own name');
-- An hour, and no longer
update architect_turns set ends_at = now() - interval '1 second' where ended_at is null;
set role authenticated;
select pg_temp.in_('a3', 'sue@smalltown-isd.example');
select t_ok(current_level() = 5 and not (my_architect() ->> 'on')::boolean, 'After the hour they are the superintendent again, with nothing run');
-- Someone else is superintendent now
select t_allowed(start_architect('Trying again')) as did \gset
select t_ok(:'did'::boolean and current_level() = 6, 'They step in again');
reset role; update people set level = 4 where email = 'sue@smalltown-isd.example'; set role authenticated;
select t_ok(current_level() = 4 and not (my_architect() ->> 'may')::boolean, 'The day they are no longer superintendent, it ends');
select t_ok(pg_temp.said(start_architect('Trying')) like 'Only a System Architect, or the superintendent%', 'and can''t be started');
reset role; update people set level = 5 where email = 'tia@smalltown-isd.example' and false; update people set level = 5 where email = 'sue@smalltown-isd.example';
set role authenticated;

-- ===== What one record sets up, the other can't approve =====
reset role;
insert into people (full_name, title, level, belongs_to, architect, org_id) select 'x', 'x', 6, id, 'Named', org_id from people where email = 'hra@smalltown-isd.example';
select t_ok(_same_person((select id from people where belongs_to = pg_temp.pid('hra@smalltown-isd.example')), pg_temp.pid('hra@smalltown-isd.example')), 'Two records of one person are one person');
select set_config('k12.org', (select org_id::text from people where email = 'hra@smalltown-isd.example'), false);
select t_ok(check_authority(pg_temp.pid('hra@smalltown-isd.example'), 'people.employee.terminate', 'human_resources', null, array[(select id from people where belongs_to = pg_temp.pid('hra@smalltown-isd.example'))]) like 'No one approves their own work%', 'so neither approves what the other made');
delete from people where belongs_to = pg_temp.pid('hra@smalltown-isd.example');
select set_config('k12.org', '', false);

-- ===== Leaving =====
insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, org_id)
  select id, current_date - 500, 'Full time', 'Salaried', 'Exempt', 'Active', org_id from people where email = 'tia@smalltown-isd.example';
set role authenticated;
select pg_temp.in_('a5', 'hra@smalltown-isd.example');
select t_ok(pg_temp.said(record_departure_notice(pg_temp.pid('tia@smalltown-isd.example'), null, current_date + 20, 'Resignation')) like '%keeps at least two. A System Architect or the superintendent names another in Core first%', 'A planned last day waits until another is named');
select t_ok(pg_temp.said(terminate_employee(pg_temp.pid('tia@smalltown-isd.example'), current_date + 20, 'Resignation')) like '%keeps at least two%', 'by the older form too');
select pg_temp.in_('a2', 'hal@smalltown-isd.example');
select t_ok((name_architect('gina@smalltown-isd.example') ->> 'have')::int = 3, 'One who went before is named again');
select pg_temp.in_('a5', 'hra@smalltown-isd.example');
select t_ok(t_allowed(record_departure_notice(pg_temp.pid('tia@smalltown-isd.example'), null, current_date + 20, 'Resignation')), 'Then the last day is recorded');
reset role;
select set_config('k12.org', (select org_id::text from people where email = 'hra@smalltown-isd.example'), false);
select t_ok(_architects() = 2, 'Someone on their way out no longer counts');
select t_ok((_departure_flags(pg_temp.pid('tia@smalltown-isd.example')))::text like '%Is a System Architect. That access ends with the rest.%', 'Human Resources sees what goes with them');
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a4', 'tia@smalltown-isd.example');
select t_allowed(start_architect()) as did \gset
select t_ok(:'did'::boolean and current_level() = 6, 'Until then they still work as one');
-- A dismissal doesn't wait
select pg_temp.in_('a5', 'hra@smalltown-isd.example');
select t_ok(t_allowed(end_access_now(pg_temp.pid('tia@smalltown-isd.example'), 'Termination')), 'A dismissal works at once');
select pg_temp.in_('a4', 'tia@smalltown-isd.example');
select t_ok(current_person_id() is null, 'and both of their records stop, the open turn too');
reset role;
select t_ok(not exists (select 1 from notifications where topic = 'core.architect_needed'), 'Two are left, so no one is asked');
insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, org_id)
  select id, current_date - 500, 'Full time', 'Salaried', 'Exempt', 'Active', org_id from people where full_name = 'Gina Ortiz (Director)';
set role authenticated;
select pg_temp.in_('a5', 'hra@smalltown-isd.example');
select t_ok(t_allowed(pause_access(pg_temp.dir(), 'Looking into a complaint')), 'A pause works at once too, on every record of the person who signed the district up');
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(current_person_id() is null, 'System Architect account included');
reset role;
select t_ok((select count(*) = 2 from notifications n join people p on p.id = n.person where n.topic = 'core.architect_needed' and p.email in ('hal@smalltown-isd.example', 'sue@smalltown-isd.example')), 'and the one left and the superintendent are asked to name another');
set role authenticated;
select pg_temp.in_('a5', 'hra@smalltown-isd.example');
select t_ok(t_allowed(resume_access(pg_temp.dir())), 'The pause ends');
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(current_level() = 6 or current_level() = 3, 'and they are back');
-- Nobody else at all: the district isn't locked out of its own setup
reset role;
update people set active = false where email in ('hal@smalltown-isd.example', 'sue@smalltown-isd.example');
set role authenticated;
select pg_temp.in_('a5', 'hra@smalltown-isd.example');
select t_ok(t_allowed(end_access_now(pg_temp.dir(), 'Termination')), 'The last one of all is dismissed');
reset role;
select t_ok((select not active from people where full_name = 'Gina Ortiz (Director)') and (select active from people where email = 'gina@smalltown-isd.example'), 'Their staff access ends. The account that runs the setup stays until someone is named');
select t_ok((_departure_flags(pg_temp.dir()))::text like '%Nobody else could run%', 'and Human Resources is told so');

-- ===== The demo =====
insert into auth.users (id, is_anonymous) values ('40000000-0000-0000-0000-0000000000d1', true);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"40000000-0000-0000-0000-0000000000d1","is_anonymous":true,"session_id":"d"}', false);
select t_allowed(start_demo('supt_hr')) as did \gset
select t_ok(:'did'::boolean and current_level() = 5, 'A visitor is the demo superintendent');
select t_allowed(start_architect('Trying it out')) as did \gset
select t_ok(:'did'::boolean and current_level() = 6 and architects_overview() ->> 'have' = '2', 'steps in as System Architect of a district with two');
select t_ok(architects_overview() -> 'architects' @> '[{"on_staff": true}]' and architects_overview() -> 'architects' @> '[{"on_staff": false}]', 'one on staff and one not');
select t_allowed(stop_architect()) as did \gset
select t_ok(:'did'::boolean and current_level() = 5, 'and goes back');
reset role;
select t_ok((select count(*) from people where belongs_to is not null and org_id = (select org_id from demo_sessions where auth_user_id = '40000000-0000-0000-0000-0000000000d1')
         and belongs_to not in (select id from people q where q.org_id = people.org_id)) = 0, 'In a private copy each record belongs to that copy''s person');
select t_ok(not has_table_privilege('authenticated', 'architect_turns', 'select') and not has_function_privilege('authenticated', '_signed_in_person()', 'execute'), 'No browser reads the turns');
