-- The shared demo copies the demo district and moves every date forward by the whole weeks since the district was seeded
-- (0185). The Transportation sample data was added to a district seeded two weeks before, so in a new demo its
-- "moved last week" read as next week and a campus point as set a fortnight from now. The seed now dates its rows from
-- the day the district was seeded, by whole weeks, so the demo shows them on the days they were meant to fall.
-- The sample dates are written in the district's own day (_tr_today), so the checks read that day too.
-- Run: core/tests/run.sh core/tests/transportation_dates_demo.test.sql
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
\set TPL 'a0000000-0000-0000-0000-000000000001'
-- The district was seeded 16 days ago; Transportation is loaded today, as it was on the live demo.
update organizations set seeded_at = now() - interval '16 days' where id = :'TPL';
\i supabase/seed/demo_transportation.sql

select t_ok((select expires from employee_credentials where org_id = :'TPL' and number = 'SAMPLE-0004') = _tr_today() - 14 + 12
        and (select due_on from tr_report_dates where org_id = :'TPL' and sample) = _tr_today() - 14 + 14,
  'Loaded two weeks after the district was seeded, the Transportation sample rows are dated from the seeding, by whole weeks');

-- Loading the seed again (Load demo) moves nothing a second time.
\i supabase/seed/demo_transportation.sql
select t_ok((select expires from employee_credentials where org_id = :'TPL' and number = 'SAMPLE-0004') = _tr_today() - 14 + 12
        and (select count(*) from tr_depots where org_id = :'TPL') = 2,
  'Loading the Transportation seed again moves no date a second time and adds no row');

create function pg_temp.visit(p_user uuid) returns uuid language plpgsql as $$
declare r jsonb;
begin
  insert into auth.users (id, is_anonymous) values (p_user, true);
  perform ops.reset_demo();                    -- the demo starts over (0730)
  set role authenticated;
  perform set_config('request.jwt.claim.sub', '', false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'is_anonymous', true)::text, false);
  r := start_demo('transportation_director');
  reset role;
  if not (r ->> 'allowed')::boolean or not (r ->> 'shared')::boolean then raise exception 'no demo: %', r; end if;
  return (r ->> 'sandbox')::uuid;
end $$;
select pg_temp.visit('00000000-0000-0000-0000-0000000000b1') as box \gset

select t_ok(not exists (select 1 from tr_campus_points where org_id = :'box' and set_at > now())
        and not exists (select 1 from tr_versions where org_id = :'box' and at > now())
        and not exists (select 1 from tr_depots where org_id = :'box' and created_at > now())
        and not exists (select 1 from tr_vehicles where org_id = :'box' and created_at > now())
        and not exists (select 1 from tr_routes where org_id = :'box' and created_at > now())
        and not exists (select 1 from tr_inspections where org_id = :'box' and submitted_at > now())
        and not exists (select 1 from tr_incidents where org_id = :'box' and occurred_at > now())
        and not exists (select 1 from tr_eligibility where org_id = :'box' and recorded_at > now())
        and (select count(*) from tr_versions where org_id = :'box') > 0,
  'In a new demo, nothing the Transportation sample says already happened is dated in the future');
select t_ok((select expires from employee_credentials where org_id = :'box' and number = 'SAMPLE-0004') = _tr_today() + 12
        and (select due_on from tr_report_dates where org_id = :'box' and sample) = _tr_today() + 14
        and exists (select 1 from absences a join people p on p.id = a.person
                     where a.org_id = :'box' and p.full_name = 'Hana Kowalski' and a.starts = _tr_today()),
  'In a new demo, the sample dates fall where they were written: an expiry in 12 days, a report due in 14, an absence today');

-- The phone's sample trips and inspections (0252) are written after the rest and moved with them. In a demo made the
-- day the file was loaded they fall back where they were placed: every trip still to go leaves on a day ahead, the
-- volleyball game within the window the seed looks in, and the one that went, and every inspection, are past.
select t_ok((select count(*) from tr_trips where org_id = :'box') = 9
        and not exists (select 1 from tr_trips where org_id = :'box' and status <> 'Completed' and leaves_at <= now())
        and (select leaves_at::date from tr_trips where org_id = :'box' and purpose = 'Varsity volleyball away game')
              between _tr_today() + 2 and _tr_today() + 45
        and not exists (select 1 from tr_trips where org_id = :'box' and status = 'Completed' and completed_at > now())
        and not exists (select 1 from tr_inspections where org_id = :'box' and day >= _tr_today() + 1),
  'In a new demo, the phone''s trips still to go leave on days ahead and what already happened stays in the past');
