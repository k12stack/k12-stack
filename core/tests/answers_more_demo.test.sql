-- Answers for Elevate, Projects and Construction, Technology and Transportation (group "more"), on the demo district.
-- Each answer is offered only to the people who open its records on the stack's own screens, answers in plain words,
-- and runs in a read-only transaction. Elevate never says a rating; the project answers keep amounts out of "quiet".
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
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('mo' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('mo' || key)::uuid, key from demo_personas where person is not null;
create function mo_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('mo' || p_persona)::uuid::text, false) $$;
-- Whether the signed-in person is offered an answer, as the App asks.
create function mo_offered(p_key text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(my_answers() -> 'items') i where i ->> 'key' = p_key) $$;
-- The answer itself, as the App asks for it; null when the person may not ask.
create function mo_answer(p_key text, p_facts jsonb default '{}') returns jsonb language sql as $$
  select case when (r ->> 'allowed')::boolean then nullif(r -> 'answer', 'null'::jsonb) end
    from (select answer_step(p_key, 'answer', jsonb_build_object('facts', p_facts)) r) x $$;
-- No level name of any framework, and no score, in an Elevate answer.
create function mo_no_rating(a jsonb) returns boolean language sql as $$
  select a::text !~* '(distinguished|accomplished|proficient|developing|improvement needed|level [0-9]|rated|rating|score)' $$;
grant execute on function mo_as(text), mo_offered(text), mo_answer(text, jsonb), mo_no_rating(jsonb) to authenticated;
set role authenticated;

-- ===== Elevate: the observations and conferences I owe =====
select mo_as('elevate_principal');
select t_ok(mo_offered('elevate.owed'), 'A principal who appraises teachers is offered "Observations and conferences I owe"');
select t_ok(a0 ->> 'say' ~ '^You have [0-9]+ items? due in the next 14 days, and [0-9]+ of them (is|are) overdue\.',
            'and hears how many are due and overdue: ' || (a0 ->> 'say'))
  from (select mo_answer('elevate.owed') as a0) x0;
select t_ok(a0 ->> 'say' like '%Demo Teacher%' and a0 -> 'rows' @> '[{"label": "Demo Teacher"}]',
            'by teacher name')
  from (select mo_answer('elevate.owed') as a0) x0;
select t_ok(exists (select 1 from jsonb_array_elements(a0 -> 'rows') r where r ->> 'detail' like 'Post-conference%'),
            'with the post-conference among them')
  from (select mo_answer('elevate.owed') as a0) x0;
select t_ok(mo_no_rating(a0), 'and no rating, level or score')
  from (select mo_answer('elevate.owed') as a0) x0;
select t_ok(a0 ->> 'link' = '#/elevate/calendar' and not (a0 ->> 'private')::boolean, 'It links to the Calendar')
  from (select mo_answer('elevate.owed') as a0) x0;
select t_ok(a0 ->> 'say' !~ '\d{4}-\d{2}-\d{2}', 'and says dates as a person does')
  from (select mo_answer('elevate.owed') as a0) x0;

select mo_as('elevate_appraiser');
select t_ok(a0 ->> 'say' like '%Lena Ortiz%' and a0 ->> 'say' not like '%Demo Teacher%',
            'The assistant principal hears only the teachers they appraise')
  from (select mo_answer('elevate.owed') as a0) x0;

select mo_as('elevate_teacher');
select t_ok(not mo_offered('elevate.owed') and a0 is null, 'A teacher who appraises no one is not offered it')
  from (select mo_answer('elevate.owed') as a0) x0;
select mo_as('elevate_coach');
select t_ok(not mo_offered('elevate.owed') and a0 is null, 'nor is a coach, who appraises no one')
  from (select mo_answer('elevate.owed') as a0) x0;
select mo_as('elevate_director');
select t_ok(not mo_offered('elevate.owed'), 'nor the Director, who appraises no one in the demo');

-- ===== Elevate: where my appraisal stands =====
select mo_as('elevate_teacher');
select t_ok(mo_offered('elevate.my_appraisal'), 'A teacher with an appraisal is offered "Where my appraisal stands"');
select t_ok(a0 ->> 'say' like 'Your T-TESS appraisal for % is in progress. Next: %It is with %',
            'and hears its stage, the next step and who has it: ' || (a0 ->> 'say'))
  from (select mo_answer('elevate.my_appraisal') as a0) x0;
select t_ok(mo_no_rating(a0), 'and no rating, not even last year''s')
  from (select mo_answer('elevate.my_appraisal') as a0) x0;
select t_ok(a0::text not like '%Jordan Patel%' and a0::text not like '%Lena Ortiz%',
            'and nothing about any other teacher')
  from (select mo_answer('elevate.my_appraisal') as a0) x0;
select t_ok(a0 ->> 'link' = '#/elevate/my-appraisal', 'It links to My appraisal')
  from (select mo_answer('elevate.my_appraisal') as a0) x0;

select mo_as('elevate_cao');
select t_ok(not mo_offered('elevate.my_appraisal') and a0 is null, 'The Chief Academic Officer, who has no appraisal in the demo, is not offered it')
  from (select mo_answer('elevate.my_appraisal') as a0) x0;
select mo_as('it_director');
select t_ok(not mo_offered('elevate.my_appraisal') and not mo_offered('elevate.owed'), 'nor is someone outside Elevate offered either answer');

-- ===== Projects: where a project stands =====
select mo_as('pm_manager');
select t_ok(mo_offered('capital.project_status') and mo_offered('capital.open_items'), 'A project manager is offered both project answers');
select t_ok(jsonb_array_length(answer_step('capital.project_status', 'choices', '{"fact": "project"}') -> 'answer') >= 3, 'and picks a project from the district''s list');
select t_ok(a0 ->> 'say' ~ '^[0-9]+ capital projects? (is|are) open\.', 'With no project named, it answers for every open project: ' || (a0 ->> 'say'))
  from (select mo_answer('capital.project_status') as a0) x0;
select t_ok(a0 ->> 'say' like 'Riverbend Elementary renovation is in construction. It has spent $% of its $% budget%Substantial completion is set for %',
            'For one project: spent against budget and substantial completion: ' || (a0 ->> 'say'))
  from (select mo_answer('capital.project_status', '{"project": "CP-DEMO1"}') as a0) x0;
select t_ok(a0 ->> 'say' like '%1 change order is waiting%3 RFIs are open%', 'with its open change orders and RFIs')
  from (select mo_answer('capital.project_status', '{"project": "CP-DEMO1"}') as a0) x0;
select t_ok((a0 ->> 'private')::boolean
            and a0 ->> 'quiet' !~ '\$'
            and a1 ->> 'quiet' !~ '\$', 'It is private, and its quiet sentence has no amount')
  from (select mo_answer('capital.project_status', '{"project": "CP-DEMO1"}') as a0) x0, (select mo_answer('capital.project_status') as a1) x1;

-- ===== Projects: change orders and RFIs waiting on us =====
select t_ok(mo_answer('capital.open_items') ->> 'say' like '2 change orders are waiting for approval:%1 RFI is waiting on the district: Door hardware at secure vestibule%',
            'Change orders and RFIs waiting on the district: ' || (mo_answer('capital.open_items') ->> 'say'));
select t_ok((a0 ->> 'private')::boolean and a0 ->> 'quiet' !~ '\$'
            and a0 ->> 'say' ~ '\$', 'with amounts aloud only in say')
  from (select mo_answer('capital.open_items') as a0) x0;
select mo_as('bo_ap_manager');
select t_ok(mo_offered('capital.open_items') and a0 is not null, 'Business and Finance staff read them too, as on the screens')
  from (select mo_answer('capital.open_items') as a0) x0;
select mo_as('hr_employee');
select t_ok(not mo_offered('capital.project_status') and a0 is null and a1 is null,
            'A teacher is offered neither')
  from (select mo_answer('capital.project_status') as a0) x0, (select mo_answer('capital.open_items') as a1) x1;
select mo_as('wo_director');
select t_ok(not mo_offered('capital.open_items'), 'nor is the Director of Maintenance');

-- ===== Technology: devices due for replacement =====
select mo_as('it_director');
select t_ok(mo_offered('technology.replacements_due'), 'The Director of Technology is offered "Devices due for replacement"');
select t_ok(a0 ->> 'say' like '% items are due for replacement this fiscal year, which ends June 30, %more come due next fiscal year.%By type%campuses with the most%',
            'and hears counts this year and next, by type and campus: ' || (a0 ->> 'say'))
  from (select mo_answer('technology.replacements_due') as a0) x0;
select t_ok(a0 ->> 'say' !~ '\$' and not (a0 ->> 'private')::boolean, 'counts only, no amounts')
  from (select mo_answer('technology.replacements_due') as a0) x0;
select t_ok(a0 ->> 'say' like '%Chromebook item%', 'One type: ' || (a0 ->> 'say'))
  from (select mo_answer('technology.replacements_due', '{"type": "Chromebook"}') as a0) x0;
select t_ok(a0 ->> 'say' like '%at Riverbend Elementary%', 'One campus: ' || (a0 ->> 'say'))
  from (select mo_answer('technology.replacements_due', '{"campus": "Riverbend Elementary"}') as a0) x0;
select t_ok(jsonb_array_length(a0 -> 'rows') between 1 and 8, 'at most 8 rows')
  from (select mo_answer('technology.replacements_due') as a0) x0;
select mo_as('it_helpdesk');
select t_ok(mo_offered('technology.replacements_due'), 'The help desk, who see equipment, are offered it');
select mo_as('supt_technology');
select t_ok(not mo_offered('technology.replacements_due') and a0 is null,
            'The superintendent, whom the Equipment screen does not show equipment to, is not')
  from (select mo_answer('technology.replacements_due') as a0) x0;
select mo_as('hr_employee');
select t_ok(not mo_offered('technology.replacements_due'), 'nor a teacher');

-- ===== Transportation: drivers out and buses down today =====
select mo_as('transportation_director');
select t_ok(mo_offered('transportation.today'), 'The Director of Transportation is offered "Drivers out and buses down today"');
select t_ok(a0 ->> 'say' like '1 driver is out today: Hana Kowalski. Route 3, Founders north needs a driver.%Bus 105%',
            'and hears who is out, the route it leaves without a driver, and the bus down: ' || (a0 ->> 'say'))
  from (select mo_answer('transportation.today') as a0) x0;
select t_ok(a0::text !~* '(sick|leave type|vacation|personal leave|medical|jury|bereavement)', 'never why a driver is off')
  from (select mo_answer('transportation.today') as a0) x0;
select t_ok(a0 ->> 'link' = '#/transportation/drivers', 'It links to Drivers')
  from (select mo_answer('transportation.today') as a0) x0;
select mo_as('transportation_specialist');
select t_ok(mo_offered('transportation.today'), 'A Routing Specialist is offered it');
select mo_as('transportation_driver');
select t_ok(not mo_offered('transportation.today') and a0 is null, 'A bus driver, who opens no office screen, is not')
  from (select mo_answer('transportation.today') as a0) x0;
select mo_as('hr_employee');
select t_ok(not mo_offered('transportation.today'), 'nor a teacher');

-- ===== All of them run read-only, as the API runs them =====
reset role;
begin read only;
set local role authenticated;
select mo_as('elevate_principal');
select t_ok(a0 ->> 'say' is not null, 'Read-only: elevate.owed')
  from (select mo_answer('elevate.owed') as a0) x0;
select mo_as('elevate_teacher');
select t_ok(a0 ->> 'say' is not null, 'Read-only: elevate.my_appraisal')
  from (select mo_answer('elevate.my_appraisal') as a0) x0;
select mo_as('pm_manager');
select t_ok(a0 ->> 'say' is not null and a1 ->> 'say' is not null, 'Read-only: capital.project_status')
  from (select mo_answer('capital.project_status') as a0) x0, (select mo_answer('capital.project_status', '{"project": "CP-DEMO1"}') as a1) x1;
select t_ok(a0 ->> 'say' is not null, 'Read-only: capital.open_items')
  from (select mo_answer('capital.open_items') as a0) x0;
select mo_as('it_director');
select t_ok(a0 ->> 'say' is not null and a1 ->> 'say' is not null, 'Read-only: technology.replacements_due')
  from (select mo_answer('technology.replacements_due') as a0) x0, (select mo_answer('technology.replacements_due', '{"type": "Chromebook"}') as a1) x1;
select mo_as('transportation_director');
select t_ok(a0 ->> 'say' is not null, 'Read-only: transportation.today')
  from (select mo_answer('transportation.today') as a0) x0;
commit;
reset role;
