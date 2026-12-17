-- Loading the demo again tops up what an earlier load could not place, and adds nothing twice. On Dec 17, 2026 the
-- live demo loaded during winter break: the phone's sample trips found no school day in the next week and were left
-- out, while the sample inspections went in. The next load must add the trips and leave the inspections as they are.
-- Run: core/tests/run.sh stacks/transportation/tests/reload_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
create temp table dr_before as
  select (select count(*) from tr_inspections) inspections, (select count(*) from tr_inspection_answers) answers,
         (select count(*) from tr_trips) trips;
select t_ok((select trips from dr_before) = 9, 'The first load places all nine sample trips');

-- As the live demo stood after a load in a break: the inspections in, the phone's six trips out.
delete from tr_trip_vehicles where trip in (select id from tr_trips where purpose in ('Varsity volleyball away game',
  'Band at the regional winter festival', 'Grade 5 visit to the county history center',
  'U.S. History classes at the state history museum', 'PE elective trip to the climbing gym', 'Kindergarten visit to the pumpkin farm'));
delete from tr_trips where purpose in ('Varsity volleyball away game', 'Band at the regional winter festival',
  'Grade 5 visit to the county history center', 'U.S. History classes at the state history museum',
  'PE elective trip to the climbing gym', 'Kindergarten visit to the pumpkin farm');
select t_ok((select count(*) from tr_trips) = 3, 'Without them the demo has its three first trips');

\i supabase/seed/demo_transportation.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select count(*) from tr_trips) = 9, 'Loading again puts the six trips back');
select t_ok((select count(*) from tr_inspections) = (select inspections from dr_before)
            and (select count(*) from tr_inspection_answers) = (select answers from dr_before), 'and adds no inspection twice');

\i supabase/seed/demo_transportation.sql
select t_ok((select count(*) from tr_trips) = 9 and (select count(*) from tr_inspections) = (select inspections from dr_before),
            'A third load changes nothing');
