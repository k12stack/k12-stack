-- The Elevate Stack's website screens on the phone (migration 0292), on the demo district: who gets each screen in the
-- phone's Areas list, that every screen a person gets has a reader that answers them (the website's own elevate_
-- function), that each role sees only its own work (a teacher their own appraisal, visits and plan; an appraiser their
-- own people; a coach the people they coach; the office stages and counts), that no student is named, and that the
-- changes the phone sends, in the shapes the phone builds them, go through the stack's own functions.
-- Fixture: the demo seeds through demo_elevate.sql, and demo_elevate_screens.sql (the Incentive allotment's records).
-- Run from the repo root, on a database with 0292 and core/tests/helpers.sql:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/elevate_screens_demo.test.sql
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
\i supabase/seed/demo_elevate_screens.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('el5' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('el5' || key)::uuid, key from demo_personas where person is not null;
create function el5_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('el5' || p_persona)::uuid::text, false) $$;
-- The person's Elevate screens, by their website menu name, in alphabetical order.
create function el5_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'elevate' and s ->> 'screen' not in ('Signatures', 'Settings', 'Import') $$;
-- The website's reader behind each phone screen.
create function el5_reader(p_screen text) returns jsonb language plpgsql as $$
begin
  return case p_screen
    when 'Overview' then elevate_home() when 'Command center' then elevate_command_center() when 'Visits' then elevate_observations()
    when 'Calendar' then elevate_calendar() when 'Growth plan' then elevate_plan() when 'Resources' then elevate_resources()
    when 'Student growth' then elevate_growth() when 'Calibration' then elevate_calibration() when 'Instruction' then elevate_instruction()
    when 'Frameworks' then elevate_frameworks() when 'Assignments' then elevate_office() when 'Incentive allotment' then elevate_tia()
    when 'Reports' then elevate_trends() when 'Rules' then elevate_rules()
    when 'Walkthrough forms' then shared_screen('elevate', 'Walkthrough forms', null, null, true) end;
end $$;
-- Every screen the person gets answers them: not nothing, and not "not yours".
create function el5_all_answer() returns boolean language plpgsql as $$
declare s text; r jsonb;
begin
  foreach s in array el5_screens() loop
    r := el5_reader(s);
    if r is null or coalesce((r ->> 'allowed')::boolean, true) is false then raise notice 'no answer on %', s; return false; end if;
  end loop;
  return true;
end $$;
-- Whether any demo student's name appears in a reader's answer.
create function el5_names_a_student(p jsonb) returns boolean language plpgsql security definer as $$
begin
  return exists (select 1 from students s where position(lower(s.first_name || ' ' || s.last_name) in lower(p::text)) > 0);
end $$;
create function el5_person(p_persona text) returns uuid language sql security definer as $$ select person from demo_personas where key = p_persona $$;
-- Checks against the tables, made as the test's owner (nobody signed in reads these tables whole).
create function el5_all(p_ids uuid[], p_table text, p_cond text) returns boolean language plpgsql security definer as $$
declare ok boolean;
begin
  execute format('select coalesce(bool_and(%s), false) and count(*) = cardinality($1) from %I where id = any ($1)', p_cond, p_table) into ok using p_ids;
  return ok;
end $$;
create function el5_count(p_table text) returns bigint language plpgsql security definer as $$
declare n bigint;
begin
  execute format('select count(*) from %I', p_table) into n;
  return n;
end $$;
create function el5_line(p_employee uuid, p_status text) returns uuid language sql security definer as $$
  select i.id from elv_plan_items i join elv_plans p on p.id = i.plan where p.employee = p_employee and (p_status is null or i.status = p_status)
   order by i.created_at, i.id limit 1 $$;
create function el5_id(p_table text, p_cond text) returns uuid language plpgsql security definer as $$
declare v uuid;
begin
  execute format('select id from %I where %s limit 1', p_table, p_cond) into v;
  return v;
end $$;
create function el5_ids(p jsonb, p_key text) returns uuid[] language sql as $$
  select coalesce(array_agg((x ->> p_key)::uuid), '{}') from jsonb_array_elements(p) x $$;
grant execute on function el5_as(text), el5_screens(), el5_reader(text), el5_all_answer(), el5_names_a_student(jsonb), el5_person(text),
  el5_all(uuid[], text, text), el5_count(text), el5_line(uuid, text), el5_id(text, text), el5_ids(jsonb, text) to authenticated;

-- ===================================================================== The screens
select t_ok((select count(*) from app_screens where stack = 'elevate' and area = 'Elevate' and may = '_el_app_may(text,text)'::regprocedure) = 15,
            'Fifteen Elevate screens are registered, in the Elevate area, following the website''s menu');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'elevate' and sort < 900)
              = array['Overview', 'Command center', 'Visits', 'Calendar', 'Growth plan', 'Resources', 'Student growth', 'Calibration',
                      'Instruction', 'Frameworks', 'Walkthrough forms', 'Assignments', 'Incentive allotment', 'Reports', 'Rules'],
            'in the website''s menu order');
select t_ok(not exists (select 1 from pg_proc p where p.proname = '_el_app_may' and not coalesce(p.proconfig, '{}') @> array['search_path=public']),
            'The new function keeps its search path');
select t_ok(not has_function_privilege('authenticated', '_el_app_may(text,text)', 'execute'), 'and nobody signed in calls it directly');
set role authenticated;

-- ===================================================================== A teacher
select el5_as('elevate_teacher');
select t_ok(el5_screens() = array['Growth plan', 'Overview', 'Resources', 'Rules', 'Visits'],
            'A teacher gets the Overview, Visits, Growth plan, Resources and Rules');
select t_ok(el5_all_answer(), 'and every one of them answers');
create temp table el5_t_home as select elevate_home() r;
select t_ok((select r ? 'employee' and not r ? 'appraiser' and not r ? 'office' and not r ? 'lead' from el5_t_home),
            'The teacher''s Overview has their own part only');
select t_ok((select r -> 'employee' -> 'evaluation' ->> 'id' = 'e1e00000-0000-0000-0000-0000000000e1' from el5_t_home),
            'and points at their own appraisal');
create temp table el5_t_visits as select elevate_observations() r;
select t_ok((select jsonb_array_length(r -> 'recorded') = 0 and jsonb_array_length(r -> 'may_visit') = 0 from el5_t_visits),
            'A teacher records no visit');
select t_ok((select jsonb_array_length(r -> 'shared_with_me') = 3 from el5_t_visits)
              and (select el5_all(el5_ids(r -> 'shared_with_me', 'id'), 'elv_observations',
                                  format('employee = %L and status = %L', el5_person('elevate_teacher'), 'Shared')) from el5_t_visits),
            'and sees the three visits shared with them, never a draft');
create temp table el5_t_plan as select elevate_plan() r;
select t_ok((select r ->> 'role' = 'self' and (r -> 'employee' ->> 'id')::uuid = el5_person('elevate_teacher') and jsonb_array_length(r -> 'items') = 3 from el5_t_plan),
            'Their growth plan is their own, with its three lines');
select t_ok(not (elevate_plan('d1000000-0000-0000-0000-000000000004') ->> 'allowed')::boolean, 'and another teacher''s plan is not theirs to read');
select t_ok((select bool_and(x ->> 'evaluation' = 'e1e00000-0000-0000-0000-0000000000e1') from jsonb_array_elements(elevate_calendar() -> 'due') x),
            'The calendar a teacher reads holds only their own appraisal''s dates');
select t_ok(elevate_command_center() is null and elevate_growth() is null and elevate_office() is null and elevate_frameworks() is null,
            'and the readers behind the office screens give them nothing');
select t_ok(not el5_names_a_student(elevate_plan()) and not el5_names_a_student(elevate_home()), 'No student is named on their screens');

-- ===================================================================== A coach
select el5_as('elevate_coach');
select t_ok(el5_screens() = array['Growth plan', 'Overview', 'Resources', 'Rules', 'Visits'],
            'A coach gets the Overview, Visits, Growth plan, Resources and Rules');
select t_ok(el5_all_answer(), 'and every one of them answers');
select t_ok((select jsonb_array_length(elevate_home() -> 'coach' -> 'teachers') = 2), 'The Overview lists the two teachers they coach');
select t_ok(elevate_plan(el5_person('elevate_teacher')) ->> 'role' = 'coach', 'and opens a coached teacher''s plan as their coach');
select t_ok(not (elevate_plan('d1000000-0000-0000-0000-000000000004') ->> 'allowed')::boolean, 'but not the plan of a teacher they don''t coach');
select t_ok(elevate_command_center() is null and not (elevate_home() ? 'appraiser'), 'A coach sees no appraisal work');

-- ===================================================================== A principal: appraiser and campus leader
select el5_as('elevate_principal');
select t_ok(el5_screens() = array['Calendar', 'Calibration', 'Command center', 'Growth plan', 'Instruction', 'Overview', 'Resources', 'Rules', 'Visits'],
            'A principal gets the appraiser''s and the campus leader''s screens, and none of the office''s');
select t_ok(el5_all_answer(), 'and every one of them answers');
create temp table el5_p_cc as select elevate_command_center() r;
select t_ok((select jsonb_array_length(r -> 'people') = 2 from el5_p_cc)
              and (select el5_all(el5_ids(r -> 'people', 'id'), 'elv_evaluations', format('appraiser = %L', el5_person('elevate_principal'))) from el5_p_cc),
            'The command center lists only the two people the principal appraises');
select t_ok((select jsonb_array_length(elevate_observations() -> 'may_visit') > 0), 'and the principal may record a visit');
select t_ok(el5_all((select array_agg(distinct (x ->> 'evaluation')::uuid) from jsonb_array_elements(elevate_calendar() -> 'due') x), 'elv_evaluations',
                    format('appraiser = %1$L or employee = %1$L', el5_person('elevate_principal'))),
            'The calendar holds only appraisals the principal does');
select t_ok(elevate_calendar() ->> 'office' = 'false' and elevate_calendar() -> 'cycles' = 'null'::jsonb, 'with no office part');
select t_ok((elevate_instruction() ->> 'office')::boolean is false, 'Instruction is for the campus the principal leads');
select t_ok(elevate_tia() is null and elevate_trends() is null, 'and the Incentive allotment and Reports give them nothing');

-- ===================================================================== An assistant principal: appraiser only
select el5_as('elevate_appraiser');
select t_ok(el5_screens() = array['Calendar', 'Calibration', 'Command center', 'Growth plan', 'Overview', 'Resources', 'Rules', 'Visits'],
            'An assistant principal gets the appraiser''s screens');
select t_ok(el5_all_answer(), 'and every one of them answers');

-- ===================================================================== The Educator Effectiveness office
select el5_as('elevate_director');
select t_ok(el5_screens() = array['Assignments', 'Calendar', 'Calibration', 'Frameworks', 'Incentive allotment', 'Instruction', 'Overview',
                                  'Reports', 'Resources', 'Rules', 'Student growth', 'Walkthrough forms'],
            'The Director of Educator Effectiveness gets the office''s screens');
select t_ok(el5_all_answer(), 'and every one of them answers');
create temp table el5_d_home as select elevate_home() r;
select t_ok((select r ? 'office' and not r ? 'appraiser' and not r ? 'employee' from el5_d_home), 'The office''s Overview is the office''s part');
select t_ok((select not (r -> 'office') ?| array['people', 'queue', 'ratings'] from el5_d_home), 'counts and dates only, no one''s appraisal');
create temp table el5_d_office as select elevate_office() r;
select t_ok((select jsonb_array_length(r -> 'appraisals') = el5_count('elv_evaluations') from el5_d_office), 'Assignments lists every appraisal');
select t_ok((select bool_and(not x ?| array['ratings', 'evidence', 'visits']) from el5_d_office, jsonb_array_elements(r -> 'appraisals') x),
            'with its stage, not its content (Educ. Code 21.355)');
select t_ok((select (r ->> 'office')::boolean and jsonb_array_length(r -> 'cycles') > 0 from (select elevate_calendar() r) c),
            'The calendar has the office''s part: cycles, orientations, second appraisals and administrators');
create temp table el5_d_tia as select elevate_tia() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'records') = 3 from el5_d_tia), 'The Incentive allotment shows the three demo records');
select t_ok((select bool_and((x ->> 'sample')::boolean) from el5_d_tia, jsonb_array_elements(r -> 'records') x), 'every one marked sample');
select t_ok((select array_agg(x ->> 'status' order by x ->> 'status') = array['Designated', 'Draft', 'Recommended'] from el5_d_tia, jsonb_array_elements(r -> 'records') x),
            'one at each stage');
select t_ok(not el5_names_a_student(elevate_growth()) and not el5_names_a_student((select r from el5_d_tia))
              and not el5_names_a_student(elevate_instruction()) and not el5_names_a_student(elevate_trends()),
            'Student growth, the Incentive allotment, Instruction and Reports name no student');
select t_ok((select bool_and(not x ? 'students') from jsonb_array_elements(elevate_growth() -> 'measures') x),
            'a growth measure carries counts, never a list of students');

select el5_as('elevate_specialist');
select t_ok(not ('Incentive allotment' = any (el5_screens())) and 'Assignments' = any (el5_screens()),
            'The appraisal specialist gets Assignments but not the Incentive allotment, which needs elevate.tia.manage');
select t_ok(el5_all_answer(), 'and every screen they get answers');

-- ===================================================================== The chief over instruction
select el5_as('elevate_cao');
select t_ok(el5_screens() = array['Frameworks', 'Incentive allotment', 'Instruction', 'Overview', 'Reports', 'Resources', 'Rules', 'Walkthrough forms'],
            'The Chief Academic Officer gets Instruction, Frameworks, Walkthrough forms, the Incentive allotment and Reports');
select t_ok(el5_all_answer(), 'and every one of them answers');

-- ===================================================================== The superintendent
select el5_as('supt_elevate');
select t_ok(el5_screens() = array['Calibration', 'Frameworks', 'Instruction', 'Overview', 'Reports', 'Resources', 'Rules', 'Student growth', 'Walkthrough forms'],
            'The superintendent, who reads every screen, gets the district''s screens but none that holds only a person''s own work');
select t_ok(el5_all_answer(), 'and every one of them answers');

-- ===================================================================== Someone with no part in Elevate
select el5_as('wo_director');
select t_ok(el5_screens() = array['Resources', 'Rules'], 'The Director of Maintenance gets Resources and Rules, which are open to every member of staff');
select t_ok(el5_all_answer(), 'and both answer');

-- ===================================================================== Changes, in the shapes the phone sends
select el5_as('elevate_teacher');
select t_ok(t_allowed(elevate_learning_record('{"kind": "Attended", "on_date": "2026-12-01", "resource": null, "title": "A district PLC on number talks (demo)",
                                               "plan_item": null, "note": null, "hours": 1.5}'::jsonb)),
            'A teacher records learning');
select t_ok(t_allowed(elevate_plan_item_save(null, jsonb_build_object('employee', el5_person('elevate_teacher'), 'need', 'Pace the closing of each lesson (demo)',
                                                                      'action', 'Time the last five minutes (demo)', 'due_on', null))),
            'adds a need to their own plan');
select t_ok(t_allowed(elevate_plan_item_save(el5_line(el5_person('elevate_teacher'), 'Planned'),
                                             '{"status": "In progress", "status_note": null, "action": "Started on Monday (demo)", "resource": null,
                                               "due_on": null, "reflection": "It is going well (demo)"}'::jsonb)),
            'updates a line with their reflection');
select t_ok(t_allowed(elevate_respond(jsonb_build_object('observation', 'e1e00000-0000-0000-0000-0000000000a5', 'body', 'Thank you; I will try it (demo)'))),
            'and answers a visit shared with them');
select t_ok(not t_allowed(elevate_cycle_save(null, '{"name": "2027-28", "starts": "2027-08-01", "ends": "2028-06-15"}'::jsonb)),
            'A teacher may not add a cycle');

select el5_as('elevate_coach');
select t_ok(t_allowed(elevate_plan_item_save(el5_line(el5_person('elevate_teacher'), 'Planned'),
                                             '{"status": "In progress", "status_note": null, "action": "Co-teach Thursday (demo)", "resource": null, "due_on": null}'::jsonb)),
            'A coach moves a coached teacher''s line along, without a reflection');
select t_ok(not t_allowed(elevate_plan_item_save(el5_line(el5_person('elevate_teacher'), null),
                                                 '{"reflection": "Not mine to write"}'::jsonb)),
            'but never writes the teacher''s reflection');

select el5_as('elevate_principal');
create temp table el5_visit as select elevate_observation_save(null, jsonb_build_object(
  'employee', el5_person('elevate_teacher'), 'purpose', 'Formative coaching', 'kind', 'Walkthrough',
  'started_at', to_char(now() - interval '1 hour', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'setting', 'Grade 3 math (demo)', 'minutes', 15)) r;
select t_ok((select t_allowed(r) and (r ->> 'id') is not null from el5_visit), 'A principal records a visit, saved as a draft');
select t_ok((select el5_all(array[(r ->> 'id')::uuid], 'elv_observations', format('status = %L and observer = %L', 'Draft', el5_person('elevate_principal'))) from el5_visit),
            'only the principal can see it');

select el5_as('elevate_appraiser');
select t_ok(t_allowed(elevate_calibration_attempt(el5_id('elv_calibration_sets', $q$status = 'Open'$q$), '{"2.4": 3, "2.5": 4}'::jsonb)),
            'An assistant principal tries the calibration set');
select t_ok((select jsonb_array_length(s -> 'my_last') = 2 from jsonb_array_elements(elevate_calibration() -> 'sets') s
              where (s ->> 'id')::uuid = el5_id('elv_calibration_sets', $q$status = 'Open'$q$)),
            'and sees their attempt beside the expert''s');

select el5_as('elevate_director');
select t_ok(t_allowed(elevate_cycle_calendar('e1e00000-0000-0000-0000-0000000000c2', '2026-08-26')), 'The office records the day the appraisal calendar was given');
select t_ok(t_allowed(elevate_measure_save(null, '{"name": "Fluency checks (demo)", "kind": "District assessment", "for_kind": "Teacher",
                                                  "method": "A fall and a spring check on the same passage set (demo)", "expected": "A gain of ten words a minute (demo)",
                                                  "source": "District reading platform (demo)", "applies_to": null}'::jsonb)),
            'drafts a growth measure');
create temp table el5_prio as select elevate_priority_save(null, '{"name": "Students explain their reasoning (demo)", "kind": "Instructional priority",
                                                                   "campus": null, "description": null}'::jsonb) r;
select t_ok((select t_allowed(r) from el5_prio), 'adds an instructional priority');
select t_ok(t_allowed(elevate_priority_link(el5_id('elv_priorities', $q$name = 'Students explain their reasoning (demo)'$q$),
                                            'e1e00000-0000-0000-0000-0000000000f1', '2.5', true)),
            'and puts it beside a dimension');
select t_ok(t_allowed(elevate_resource_save(null, '{"title": "Number talks, a starter (demo)", "kind": "Article or guide", "source": "District math office (demo)",
                                                   "url": null, "description": null, "roles": ["Teacher"], "licence": null, "accessibility": null}'::jsonb)),
            'adds a resource to the library');
select t_ok(t_allowed(elevate_resource_link(el5_id('elv_resources', $q$title = 'Number talks, a starter (demo)'$q$), 'T-TESS', '2.5', null, true)),
            'and files it under a dimension');
select t_ok(t_allowed(elevate_cycle_save(null, '{"name": "2027-28", "starts": "2027-08-01", "ends": "2028-06-15"}'::jsonb)), 'adds the next cycle');
create temp table el5_coach as select elevate_coach_assign(el5_person('elevate_coach'), 'd1000000-0000-0000-0000-000000000004', current_date, null, 'Openings (demo)') r;
select t_ok((select t_allowed(r) from el5_coach), 'assigns a coach');
select t_ok(t_allowed(elevate_coach_end(el5_id('elv_coaches', format('coach = %L and employee = %L', el5_person('elevate_coach'), 'd1000000-0000-0000-0000-000000000004')),
                                        current_date + 30)),
            'and ends the coaching');

-- ===================================================================== Not signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(coalesce(array_length(el5_screens(), 1), 0) = 0, 'Nobody signed in gets an Elevate screen');
select t_ok(elevate_home() ->> 'allowed' = 'false' and elevate_rules() is null, 'and reads nothing');
reset role;
