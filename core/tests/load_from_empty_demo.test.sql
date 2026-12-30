-- Loading the samples from empty (0730): the original is emptied, every seed file is loaded again and today's demo starts over from
-- it, in one transaction. A file that fails changes nothing, and visitors keep the demo they have.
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
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_elevate_screens.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_grants_plans.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_signature_todos.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql
\i supabase/seed/demo_work_orders.sql
\i supabase/seed/demo_tickets.sql
\i supabase/seed/demo_facility_rentals_screens.sql
\i supabase/seed/demo_rentals_transfers.sql
\i supabase/seed/demo_forms.sql
\i supabase/seed/demo_checkout.sql
\i supabase/seed/demo_order_lines.sql
\i supabase/seed/demo_time_off.sql
\i supabase/seed/demo_contracts.sql
\i supabase/seed/demo_time_pay.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_architects.sql
\i supabase/seed/demo_help_desk.sql
\i supabase/seed/demo_board_desk.sql
\i supabase/seed/demo_attendance_follow_up.sql
\i supabase/seed/demo_assets_checks.sql
\i supabase/seed/demo_records_release.sql
\i supabase/seed/demo_counsel.sql
\i supabase/seed/demo_goals.sql
\i supabase/seed/demo_forecast.sql
\i supabase/seed/demo_sites.sql
\i supabase/seed/demo_capital.sql
\i supabase/seed/demo_areas.sql
\i supabase/seed/demo_bids.sql
\i supabase/seed/demo_family.sql
\i supabase/seed/demo_hr_group.sql
\i supabase/seed/demo_office_files.sql
\i supabase/seed/demo_accessible_spanish.sql
\i supabase/seed/demo_groups_and_behind.sql
\i supabase/seed/demo_class_notices.sql
\i supabase/seed/demo_student_system.sql
\i supabase/seed/demo_young_children.sql
\i supabase/seed/demo_outside_tools.sql
\i supabase/seed/demo_district_tests.sql
\i supabase/seed/demo_benefits.sql
\i supabase/seed/demo_vendors.sql
\i supabase/seed/demo_repairs.sql
\i supabase/seed/demo_new_hires.sql
\i supabase/seed/demo_day_times.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set ANA '00000000-0000-0000-0000-0000000000f1'
insert into auth.users (id, is_anonymous) values (:'ANA', true);
create function pg_temp.rows_in(p_org uuid) returns table (tbl text, n bigint) language plpgsql as $$
declare t regclass; begin
  for t in select a.attrelid::regclass from pg_attribute a join pg_class c on c.oid = a.attrelid where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.attname = 'org_id' and not a.attisdropped loop
    return query execute format('select %L::text, count(*) from %s where org_id = $1 having count(*) > 0', t, t) using p_org;
  end loop; end $$;
-- every reference in the original and in today's demo leads to a row of the same district
create function pg_temp.lost() returns table (says text) language plpgsql as $$
declare f record; k bigint; begin
  for f in select c.conrelid::regclass as ch, a.attname as col, c.confrelid::regclass as pa, pa.attname as pcol,
                  exists (select 1 from pg_attribute x where x.attrelid = c.confrelid and x.attname = 'org_id' and not x.attisdropped) as walled
             from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1] join pg_attribute pa on pa.attrelid = c.confrelid and pa.attnum = c.confkey[1]
            where c.contype = 'f' and array_length(c.conkey, 1) = 1 and c.connamespace = 'public'::regnamespace and c.confrelid <> 'organizations'::regclass
              and exists (select 1 from pg_attribute x where x.attrelid = c.conrelid and x.attname = 'org_id' and not x.attisdropped) loop
    execute format('select count(*) from %s c where c.%I is not null and not exists (select 1 from %s p where p.%I = c.%I %s)', f.ch, f.col, f.pa, f.pcol, f.col, case when f.walled then 'and p.org_id = c.org_id' else '' end) into k;
    if k > 0 then says := format('%s.%s: %s', f.ch, f.col, k); return next; end if;
  end loop; end $$;

select ops.tend_demo() \g /dev/null
create temp table before_ as select * from pg_temp.rows_in(:'TPL');
select id as demo1 from organizations where shared \gset
select set_config('request.jwt.claims', json_build_object('sub', :'ANA', 'is_anonymous', true)::text, false) \g /dev/null
select start_demo('wo_director') \g /dev/null
select set_config('request.jwt.claims', '', false), set_config('k12.org', '', false) \g /dev/null
insert into settings (org_id, key, value, basis) values (:'TPL', 'district_only_here', '"kept"', 'A test');
update organizations set seeded_at = now() - interval '22 days' where id = :'TPL';

-- ===== A file near the end fails =====
create function public.no_vendor() returns trigger language plpgsql as $$ begin raise exception 'this file is broken'; end $$;
create trigger zz_no before insert on vendor_requests for each row execute function no_vendor();
select max(id) as was from audit_log \gset
\set out `bash scripts/load-demo.sh --from-empty ':DBNAME' 2>&1 | tail -1`
select t_ok(:'out' = 'A file failed, so nothing was changed.', 'A load with a broken file says so: ' || :'out');
select t_ok(not exists (select * from pg_temp.rows_in(:'TPL') except select tbl, n + (tbl = 'settings')::int from before_) and (select id from organizations where shared) = :'demo1', 'and the original and today''s demo are as they were');
drop trigger zz_no on vendor_requests;

-- ===== All of them load =====
\set out `bash scripts/load-demo.sh --from-empty ':DBNAME' 2>&1 | tail -1`
select t_ok(:'out' ~ '^Demo district loaded from empty', 'The samples load from empty: ' || :'out');
select t_ok((select (seeded_at at time zone 'America/Chicago')::date = (now() at time zone 'America/Chicago')::date from organizations where id = :'TPL'), 'Every sample is from one day, today');
-- some rolls and grades are drawn by chance, so those two come out a few rows apart
select t_ok(count(*) = 0, 'with the same number of rows in every table as a first load: ' || coalesce(string_agg(concat_ws(' ', coalesce(b.tbl, a.tbl), b.n, a.n), '; '), 'all'))
  from before_ b full join (select * from pg_temp.rows_in(:'TPL')) a using (tbl)
 where a.n is distinct from b.n + (tbl = 'settings')::int and tbl not in ('audit_log', 'attendance_rolls', 'posted_grades', 'attendance') ;
select t_ok(count(*) = 0, 'Every reference leads to a row of the same district: ' || coalesce(string_agg(says, '; '), 'all')) from pg_temp.lost();
select t_ok(exists (select 1 from settings where org_id = :'TPL' and key = 'district_only_here'), 'The district''s settings stay');
select t_ok((select count(*) from demo_personas) > 90 and (select count(*) = 1 and bool_and(id <> :'demo1') from organizations where shared), 'Every demo login is there, and today''s demo started over from it');
select set_config('request.jwt.claims', json_build_object('sub', :'ANA', 'is_anonymous', true)::text, false) \g /dev/null
select t_ok(current_org() = (select id from organizations where shared) and whoami() -> 'person' ->> 'name' = 'Demo Maintenance Director', 'A visitor stays the person they were');
