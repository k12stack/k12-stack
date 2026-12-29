-- The Maintenance screens on the phone (migration 0282), on the demo district: Overview, Assets and PM, Inspections,
-- Campus health and Parts. Who gets each one in my_app_areas() follows the website's menu (0281); each reader returns
-- rows on the demo, refuses someone the website wouldn't show them to, and shows no more than the website's own
-- row security gives the same person.
-- Run from the repo root, on a database with 0282 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/maintenance_screens_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('wo3' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('wo3' || key)::uuid, key from demo_personas where person is not null;
create function wo3_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('wo3' || p_persona)::uuid::text, false) $$;
-- The person's Maintenance screens, by their website menu name.
create function wo3_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by 1), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'work_orders' $$;
-- What the district holds, counted as the test's owner (nobody signed in reads these tables whole).
create function wo3_count(p_what text) returns bigint language plpgsql security definer as $$
declare n bigint;
begin
  execute format('select count(*) from %s', p_what) into n;
  return n;
end $$;
grant execute on function wo3_as(text), wo3_screens(), wo3_count(text) to authenticated;

select t_ok((select count(*) from app_screens where stack = 'work_orders'
              and screen in ('Overview', 'Assets and PM', 'Inspections', 'Campus health', 'Parts')
              and area = 'Maintenance' and may = '_app_menu_may(text,text)'::regprocedure) = 5,
            'Five Maintenance screens are registered, in the Maintenance area, following the website''s menu');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'work_orders' and sort < 100)
              = array['Overview', 'Give out work', 'Calendar', 'Assets and PM', 'Procedures', 'Inspections', 'Checklists', 'Campus health', 'Cleanliness', 'Parts', 'Asbestos and pests'],
            'in the website''s menu order, with Cleanliness where it was');
set role authenticated;

-- ===================================================================== Maintenance staff
select wo3_as('wo_director');
select t_ok(wo3_screens() @> array['Overview', 'Assets and PM', 'Inspections', 'Campus health', 'Parts'],
            'The Director of Maintenance gets all five screens');

create temp table wo3_ov as select wo_app_overview() r;
select t_ok((select (r ->> 'allowed')::boolean and r ->> 'scope' = 'district' from wo3_ov), 'The overview is the whole district''s');
select t_ok((select (r ->> 'open')::int > 0 and (r ->> 'open')::int + (r ->> 'completed')::int = wo3_count('work_orders') from wo3_ov),
            'and counts every work order, open and completed');
select t_ok((select jsonb_array_length(r -> 'campuses') = 6 from wo3_ov), 'with the six demo campuses'' health');
select t_ok((select (r ->> 'inspections_overdue') is not null and (r ->> 'pm_overdue') is not null from wo3_ov),
            'and the inspection and PM counts');
select t_ok((select jsonb_array_length(r -> 'urgent') <= 8 from wo3_ov)
              and (select coalesce(bool_and(x ->> 'sla' = 'Breached' or x ->> 'priority' = 'Emergency'), true)
                     from wo3_ov, jsonb_array_elements(r -> 'urgent') x),
            'Most urgent is only work past its deadline or an emergency, eight at most');
select t_ok((select sum((x ->> 'open')::int) from wo3_ov, jsonb_array_elements(r -> 'by_category') x) = (select (r ->> 'open')::int from wo3_ov),
            'Open by category adds up to the open count');

create temp table wo3_as_ as select wo_app_assets() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'assets') = wo3_count('asset_status') from wo3_as_),
            'Assets and PM lists every demo asset');
select t_ok((select (r ->> 'count')::int = jsonb_array_length(r -> 'assets') and jsonb_array_length(r -> 'campuses') > 0
                and jsonb_array_length(r -> 'categories') > 0 from wo3_as_),
            'with its counts, the campuses and the district''s categories for a new asset');
select t_ok((select (r ->> 'can_add')::boolean from wo3_as_), 'and the director may add an asset');

create temp table wo3_in as select wo_app_inspections() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'due') = wo3_count('inspections_due') from wo3_in),
            'Inspections lists every checklist due');
select t_ok((select bool_and(jsonb_array_length(x -> 'items') > 0) from wo3_in, jsonb_array_elements(r -> 'due') x),
            'each with its checklist items to walk through');
select t_ok((select jsonb_array_length(r -> 'recent') between 1 and 30 from wo3_in), 'and the recent results, thirty at most');
select t_ok((select (r ->> 'can_record')::boolean from wo3_in), 'and the director may record one');

create temp table wo3_ch as select wo_app_campus_health() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'campuses') = 6 from wo3_ch),
            'Campus health lists the six campuses');
select t_ok((select bool_and((x ->> 'health')::int between 0 and 100 and x ->> 'tone' in ('ok', 'warn', 'bad'))
               from wo3_ch, jsonb_array_elements(r -> 'campuses') x),
            'each with a health score from 0 to 100 and its band');
select t_ok((select bool_and(jsonb_array_length(x -> 'open_orders') <= 8) from wo3_ch, jsonb_array_elements(r -> 'campuses') x),
            'and at most eight of its open work orders');

create temp table wo3_pa as select wo_app_parts() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'stock') = wo3_count('inventory')
                and jsonb_array_length(r -> 'used') = wo3_count('work_order_parts') from wo3_pa),
            'Parts shows the stock and the parts issued');
select t_ok((select bool_and((x ->> 'reorder')::boolean = ((x ->> 'on_hand')::numeric <= (x ->> 'reorder_point')::numeric))
               from wo3_pa, jsonb_array_elements(r -> 'stock') x),
            'and marks a part to reorder when it is at or under its reorder point');

select wo3_as('wo_tech');
select t_ok(wo3_screens() @> array['Overview', 'Assets and PM', 'Inspections', 'Campus health', 'Parts'],
            'A Maintenance technician gets the five screens too');
select t_ok((wo_app_parts() ->> 'allowed')::boolean, 'and reads Parts');

-- ===================================================================== The cabinet
select wo3_as('bo_finance_chief');
select t_ok(wo3_screens() = array['Overview'], 'The CFO, in the cabinet, gets the Maintenance overview only');
create temp table wo3_cfo as select wo_app_overview() r;
select t_ok((select (r ->> 'allowed')::boolean and r ->> 'scope' = 'mine' from wo3_cfo),
            'and sees only the work orders they asked for or are assigned');
select t_ok((select (r ->> 'open')::int + (r ->> 'completed')::int = (select count(*) from work_orders) from wo3_cfo),
            'which is what the website''s row security gives them');
select t_ok((select jsonb_array_length(r -> 'campuses') = 0 and (r ->> 'pm_overdue') is null
                and (r ->> 'inspections_overdue') is null from wo3_cfo),
            'with no campus health, PM or inspection counts, which are Maintenance staff''s');
select t_ok(not (wo_app_assets() ->> 'allowed')::boolean and not (wo_app_inspections() ->> 'allowed')::boolean
              and not (wo_app_campus_health() ->> 'allowed')::boolean,
            'Assets, Inspections and Campus health say they are for Maintenance staff');
select t_ok(not (wo_app_parts() ->> 'allowed')::boolean, 'and so does Parts, though Business and Finance sees the warehouse stock');

-- ===================================================================== Outsiders
select wo3_as('fr_director');
select t_ok(coalesce(array_length(wo3_screens(), 1), 0) = 0 or not ('Overview' = any (wo3_screens())),
            'The Facility Rentals director gets no Maintenance overview');
select t_ok(not (wo_app_overview() ->> 'allowed')::boolean, 'and the reader refuses them');
select t_ok(length(wo_app_overview() ->> 'reason') > 20, 'saying why');

select wo3_as('hr_employee');
select t_ok(not ('Overview' = any (wo3_screens())) and not ('Parts' = any (wo3_screens())), 'An employee gets none of the five');
select t_ok(not (wo_app_overview() ->> 'allowed')::boolean and not (wo_app_assets() ->> 'allowed')::boolean
              and not (wo_app_inspections() ->> 'allowed')::boolean and not (wo_app_campus_health() ->> 'allowed')::boolean
              and not (wo_app_parts() ->> 'allowed')::boolean,
            'and every reader refuses them');
select t_ok((select count(*) from inspections) = 0 and (select count(*) from work_order_parts) = 0,
            'and reads no inspection or part rows directly');

-- ===================================================================== The superintendent
select wo3_as('supt_work_orders');
select t_ok(wo3_screens() @> array['Overview', 'Assets and PM', 'Inspections', 'Campus health', 'Parts'],
            'The superintendent, who reads everything, gets the five screens');
select t_ok((wo_app_campus_health() ->> 'allowed')::boolean and (wo_app_overview() ->> 'scope') = 'district',
            'and reads the whole district');
select t_ok(not (wo_app_assets() ->> 'can_add')::boolean and not (wo_app_inspections() ->> 'can_record')::boolean,
            'but is not offered adding an asset or recording an inspection');

-- ===================================================================== Not signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not (wo_app_overview() ->> 'allowed')::boolean and not (wo_app_parts() ->> 'allowed')::boolean,
            'Nobody signed in reads anything');
reset role;
