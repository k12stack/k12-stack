-- Answers for Safety and Security, Facility Rentals and Energy (migration 0276), on the demo district. Each answer
-- is offered to the people who open its stack's screens, by the stack's own read rule, and to no one else; each reads.
-- Run from the repo root, on a database with ops.sql applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/answers_ops_demo.test.sql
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
insert into auth.users (id, is_anonymous) select md5('op' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('op' || key)::uuid, key from demo_personas where person is not null;
create function op_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('op' || p_persona)::uuid::text, false) $$;
-- Is this answer on the person's list, as the app reads it.
create function op_offered(p_key text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' = p_key) $$;
-- The answer itself, as the app asks for it.
create function op_ask(p_key text, p_facts jsonb default '{}') returns jsonb language sql as $$
  select answer_step(p_key, 'answer', jsonb_build_object('facts', p_facts)) -> 'answer' $$;
create function op_refused(p_key text) returns boolean language sql as $$
  select not op_offered(p_key) and not coalesce((answer_step(p_key, 'answer', '{"facts":{}}') ->> 'allowed')::boolean, false)
     and answer_step(p_key, 'answer', '{"facts":{}}') -> 'answer' is null $$;
grant execute on function op_as(text), op_offered(text), op_ask(text, jsonb), op_refused(text) to authenticated;
-- The year's duties fall due at the end of a month, so in its last week some are due "in the next 7 days". First the
-- answer when one is, then the same week with those duties a day past it, so the rest reads the same on every day.
update ss_calendar_items set due_on = _ss_today() + 8 where org_id = 'a0000000-0000-0000-0000-000000000001' and status = 'Open' and due_on between _ss_today() and _ss_today() + 7;
create temp table one_duty as select i.id, i.title, i.due_on from ss_calendar_items i join records r on r.id = i.campus
  where i.org_id = 'a0000000-0000-0000-0000-000000000001' and r.key = 'RBE' and i.status = 'Open' and i.due_on > _ss_today() + 7 order by i.due_on, i.id limit 1;
update ss_calendar_items set due_on = _ss_today() + 3 where id = (select id from one_duty);
select op_as('safety_director');
set role authenticated;
select t_ok(op_ask('safety.this_week') ->> 'say' like 'You have 1 duty due in the next 7 days at your 3 campuses or for the district. The first is % at Riverbend Elementary, due %',
            'This week: a duty due in three days is counted, and its campus is named');
reset role;
update ss_calendar_items i set due_on = o.due_on from one_duty o where i.id = o.id;
set role authenticated;

-- ===================================================================== Safety and Security
select op_as('safety_director');
select t_ok(op_offered('safety.this_week') and op_offered('safety.drills'), 'The Safety Director is offered both safety answers');
select t_ok((select x ->> 'app' = 'safety' and x ->> 'title' = 'What my campus owes this week' and x -> 'private' = 'false'
               from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' = 'safety.this_week'), 'described as a safety answer with no money in it');
select t_ok(op_ask('safety.this_week') ->> 'say' like 'Nothing is overdue or due in the next 7 days at your 3 campuses or for the district.%',
            'This week: nothing is overdue or due at the three campuses or for the district');
select t_ok(op_ask('safety.this_week') ->> 'say' like '%door inspection is not recorded yet at Lakeview Middle and Riverbend Elementary%'
            and op_ask('safety.this_week') ->> 'say' like '%5 door or lock reports are open, 1 fixed and waiting for a re-check.',
            'and names the campuses still owing this week''s door inspection, and the open door and lock reports');
select t_ok(jsonb_array_length(op_ask('safety.this_week') -> 'rows') = 4 and op_ask('safety.this_week') ->> 'link' = '#/safety/today',
            'one row for each campus and one for the district, linked to Safety today');
select t_ok(op_ask('safety.drills') ->> 'say' like 'The next drill is a lockdown drill at Lakeview Middle on %, led by %. 1 more is planned after it.%',
            'Next drill: the lockdown drill at Lakeview Middle, with who leads it');
select t_ok(op_ask('safety.drills') ->> 'say' like '%No drill is waiting to be logged and no drill is overdue.', 'and nothing waits to be logged');
select t_ok(op_ask('safety.drills') ->> 'say' !~ '\((demo|synthetic)\)', 'and the sample marks are not read aloud');

select op_as('safety_principal');
select t_ok(op_offered('safety.this_week') and op_offered('safety.drills'), 'A principal is offered both, for their own campus');
select t_ok(jsonb_array_length(answer_step('safety.this_week', 'choices', '{"fact":"campus_key"}') -> 'answer') = 1
            and answer_step('safety.this_week', 'choices', '{"fact":"campus_key"}') -> 'answer' -> 0 ->> 'value' = 'RBE', 'and can choose only Riverbend Elementary');
select t_ok(op_ask('safety.this_week') ->> 'say' like 'Nothing is overdue or due in the next 7 days at Riverbend Elementary.%'
            and jsonb_array_length(op_ask('safety.this_week') -> 'rows') = 1, 'This week: their own campus only');
select t_ok(op_ask('safety.this_week', '{"campus_key":"FHS"}') -> 'facts' = '{}'::jsonb
            and op_ask('safety.this_week', '{"campus_key":"FHS"}') ->> 'say' not like '%Founders%', 'Asking for another campus answers for their own, not Founders High');
select t_ok(op_ask('safety.drills') ->> 'say' like 'The next drill is a secure drill on %' and op_ask('safety.drills')::text not like '%Lakeview%',
            'Next drill: Riverbend''s secure drill, and nothing of another campus');

select op_as('pm_chief');
select t_ok(op_offered('safety.this_week') and op_offered('safety.drills'), 'The chief over Safety and Security is offered both');

select op_as('campus_teacher');
select t_ok(op_refused('safety.this_week') and op_refused('safety.drills'), 'A teacher is offered neither safety answer and gets none');
select op_as('fr_director');
select t_ok(op_refused('safety.this_week') and op_refused('safety.drills'), 'Nor is the Facility Rentals Director');
-- The superintendent reads Safety by standing, and the stack writes each such read down. An answer can write nothing,
-- so it is not offered: the screens, which log the read, are.
select op_as('supt_safety');
select t_ok(op_refused('safety.this_week') and op_refused('safety.drills'), 'The superintendent, whose reads the stack logs, is not offered them');

-- ===================================================================== Facility Rentals
select op_as('fr_director');
select t_ok(op_offered('rentals.booked') and op_offered('rentals.requests'), 'The Facility Rentals Director is offered both rental answers');
select t_ok(op_ask('rentals.booked') ->> 'say' like 'Nothing is booked in the next 7 days. The next booking is U10 soccer indoor practice in the Main gym at Riverbend Elementary on %',
            'What''s booked: nothing in the next 7 days, and the next booking');
-- The PTA dinner is seeded 16 days from the day the demo loads (supabase/seed/demo.sql), so the test asks for that day.
select jsonb_build_object('day', to_char(current_date + 16, 'FMMonth FMDD')) as bk_ask, to_char(current_date + 16, 'FMDay, FMMonth FMDD') as bk_said \gset
select t_ok((op_ask('rentals.booked', :'bk_ask') ->> 'count')::int = 2
            and op_ask('rentals.booked', :'bk_ask') ->> 'say' like 'There are 2 bookings on ' || :'bk_said' || '. The first is PTA fall fundraiser dinner in the Cafeteria at Riverbend Elementary at %',
            'On a day said in words: the two bookings that day, the first named');
select t_ok(op_ask('rentals.booked', :'bk_ask') -> 'rows' -> 0 ->> 'detail' like 'Cafeteria, Riverbend Elementary. Riverbend PTA, %',
            'each row names the venue and the organization');
select t_ok(jsonb_array_length(answer_step('rentals.booked', 'choices', '{"fact":"venue"}') -> 'answer') = 6, 'The venues are the district''s own list');
select t_ok((op_ask('rentals.booked', jsonb_build_object('venue', (select x ->> 'value' from jsonb_array_elements(answer_step('rentals.booked', 'choices', '{"fact":"venue"}') -> 'answer') x
                                                                    where x ->> 'label' = 'Main gym, Riverbend Elementary'), 'day', to_char(current_date + 16, 'YYYY-MM-DD'))) ->> 'count')::int = 1,
            'At one venue on one day: only that venue''s booking');
select t_ok(op_ask('rentals.booked', '{"day":"blue moon"}') -> 'missing' = '["day"]'::jsonb, 'Words that are not a day ask for the day again');
select t_ok((op_ask('rentals.requests') ->> 'count')::int = 5
            and op_ask('rentals.requests') ->> 'say' like '5 rental requests wait on you. The soonest is Coaches certification class for Demo Soccer Club in the Library at Oak Park Middle on %',
            'Requests: the Director may approve all five, soonest first');
select op_as('fr_coordinator');
select t_ok((op_ask('rentals.requests') ->> 'count')::int = 0
            and op_ask('rentals.requests') ->> 'say' = 'No rental request is waiting on you. 5 requests you entered wait on someone else, since no one approves their own.',
            'The Coordinator entered all five, so none waits on them, and the answer says why');

select op_as('campus_teacher');
select t_ok(op_refused('rentals.booked') and op_refused('rentals.requests'), 'A teacher is offered neither rental answer and gets none');
select op_as('energy_manager');
select t_ok(op_refused('rentals.booked') and op_refused('rentals.requests'), 'Nor is the Energy Manager');
select op_as('supt_facility_rentals');
select t_ok(op_offered('rentals.booked') and op_refused('rentals.requests'), 'The superintendent reads the bookings, and approves no rental request');

-- ===================================================================== Energy
select op_as('energy_manager');
select t_ok(op_offered('energy.month') and op_offered('energy.bills'), 'The Energy Manager is offered both energy answers');
select t_ok((select bool_and((x -> 'private')::boolean) from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' in ('energy.month', 'energy.bills')),
            'both are marked private: they carry dollars');
select t_ok(op_ask('energy.month') ->> 'say' ~ '^In [A-Z][a-z]+, the latest month fully billed, utilities at the 6 campuses cost \$[0-9,]+, (up|down) [0-9]+% (on|from) last [A-Z][a-z]+ and [0-9]+% (over|under) budget\.',
            'This month: the latest month fully billed, against last year and budget');
select t_ok(op_ask('energy.month') ->> 'quiet' !~ '\$' and op_ask('energy.month') ->> 'quiet' like '%The amounts are on your screen.', 'and its quiet sentence names no amount');
select t_ok(op_ask('energy.month') -> 'rows' -> 0 ->> 'label' = 'Riverbend Elementary' and op_ask('energy.month') -> 'rows' -> 0 ->> 'tone' = 'bad',
            'Riverbend Elementary, furthest over budget, comes first');
select t_ok(jsonb_array_length(op_ask('energy.month', jsonb_build_object('site', (select x ->> 'value' from jsonb_array_elements(answer_step('energy.month', 'choices', '{"fact":"site"}') -> 'answer') x
                                                                                  where x ->> 'label' = 'Founders High'))) -> 'rows') = 1
            and op_ask('energy.month', jsonb_build_object('site', (select x ->> 'value' from jsonb_array_elements(answer_step('energy.month', 'choices', '{"fact":"site"}') -> 'answer') x
                                                                    where x ->> 'label' = 'Founders High'))) ->> 'say' like '%utilities at Founders High cost%',
            'For one campus: that campus alone');
select t_ok(op_ask('energy.bills') ->> 'say' like '3 bills look high or wrong: account TGE-106 costs 42% more per unit, account TGE-104 is 30% above its usual cost and account TGE-102 carries a late fee.%',
            'Bills: the three that look high or wrong, and why');
select t_ok(op_ask('energy.bills') ->> 'say' like '%3 flagged bills need your review%', 'the Manager did not enter them, so the review is theirs');
select t_ok(op_ask('energy.bills') ->> 'quiet' !~ '\$' and op_ask('energy.bills') ->> 'link' = '#/energy/bills', 'and the quiet sentence names no amount');
select op_as('energy_specialist');
select t_ok(op_ask('energy.bills') ->> 'say' like '%3 flagged bills need a review by someone other than the person who entered them%',
            'The Specialist entered them, so the review waits on someone else');
select op_as('bo_finance_chief');
select t_ok(op_offered('energy.month') and op_offered('energy.bills'), 'A chief reads the Energy screens, so is offered both');

select op_as('campus_teacher');
select t_ok(op_refused('energy.month') and op_refused('energy.bills'), 'A teacher is offered neither energy answer and gets none');
select op_as('fr_director');
select t_ok(op_refused('energy.month') and op_refused('energy.bills'), 'Nor is the Facility Rentals Director');

-- ===================================================================== Read only, as the API runs them
reset role;
begin read only;
set local role authenticated;
select op_as('safety_director');
select t_ok(op_ask('safety.this_week') ? 'say' and op_ask('safety.drills') ? 'say', 'Safety answers run in a read-only transaction');
select op_as('fr_director');
select t_ok(op_ask('rentals.booked', '{"day":"Saturday"}') ? 'say' and op_ask('rentals.requests') ? 'say', 'Rental answers run in a read-only transaction');
select op_as('energy_manager');
select t_ok(op_ask('energy.month') ? 'say' and op_ask('energy.bills') ? 'say', 'Energy answers run in a read-only transaction');
commit;
