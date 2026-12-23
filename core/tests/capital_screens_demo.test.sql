-- The capital plan, the facility plan, project cash, schedules and closeout (0470 to 0479) on the demo district: a person confirms
-- every need, the money is never spent twice, what is left out is shown, a schedule is read from the file a contractor sends, and
-- equipment reaches Maintenance by an event.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_forecast.sql
\i supabase/seed/demo_sites.sql
\i supabase/seed/demo_capital.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fd' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fd' || key)::uuid, key from demo_personas where person is not null;
insert into auth.users (id, email, email_confirmed_at) values (md5('c1')::uuid, 'marisol.trent@gulfcoastbuilders.example', now()), (md5('c2')::uuid, 'someone.else@another.example', now()), (md5('c3')::uuid, 'owen.pike@gulfcoastbuilders.example', now());
create function fd_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fd' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('fd' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_con(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5(p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5(p)::uuid, 'role', 'authenticated', 'email', (select email from auth.users where id = md5(p)::uuid))::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_s(p_screen text, p_ref text default null) returns jsonb language sql as $$ select shared_screen('projects', p_screen, p_ref, null, true) $$;
create function fd_find(j jsonb, p_title text) returns jsonb language sql as $$ select r from jsonb_array_elements(j -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'title' = p_title limit 1 $$;
create function fd_acts(j jsonb) returns text language sql as $$ select string_agg(a ->> 'id', ',' order by a ->> 'id') from jsonb_array_elements(j -> 'actions') a $$;
create function fd_today() returns date language sql security definer as $$ select _gov_today() $$;
alter function fd_con(text) security definer;
create function fd_shut(p_sql text) returns boolean language plpgsql as $$ declare j jsonb; begin execute p_sql into j; return not coalesce((j ->> 'allowed')::boolean, false); exception when others then return true; end $$;
grant execute on function fd_shut(text) to authenticated;
grant execute on function fd_as(text), fd_con(text), fd_s(text, text), fd_find(jsonb, text), fd_acts(jsonb), fd_today() to authenticated;
set role authenticated;

-- ===== 1. What the buildings need =====
select fd_as('pm_director');
select t_ok((select count(*) from facility_needs where status = 'Suggested' and found_by = 'K12 Stack') >= 2 and not exists (select 1 from facility_needs where status = 'Suggested' and confirmed_by is not null), 'K12 Stack suggests needs from Maintenance''s records and confirms none itself');
select count(*) as n0 from facility_needs \gset
select t_ok((find_facility_needs() ->> 'found')::int = 0, 'Looking again adds nothing twice');
select t_ok((select count(*) from facility_needs) = :n0, 'and the list is as it was');
select id as loc from records where kind = 'location' and key = 'LMS' \gset
select id as uc from unit_costs where name = 'Roof replacement' \gset
select save_facility_need(:'loc', 'Test roof', 'Building condition', null, null, :'uc', 1000, 1, 5) ->> 'id' as nr \gset
select t_ok((select cost = 24500 and cost_year = extract(year from current_date)::int - 1 and cost_basis like '1000 square foot at $24.50%' from facility_needs where id = :'nr'), 'A need priced by unit cost keeps the unit, the price and its year');
select t_ok(save_facility_need(:'loc', 'Bad score', 'Safety', null, 100, null, null, 9) ->> 'reason' like '%0 to 5%', 'A score is from 0 to 5');
select t_ok(not t_allowed(close_facility_need(:'nr', 'Set aside')) and t_allowed(close_facility_need(:'nr', 'Set aside', 'Done under warranty')), 'Setting a need aside says why');
select t_ok(not t_allowed(save_unit_cost('Paint', 'square foot', 2, 2026, '')), 'A unit cost says where it is from');

-- ===== 2. The plan =====
select id as pl from capital_plans limit 1 \gset
select t_ok(save_capital_plan('Bad weights', fiscal_year() + 1, 5, 4, null, 50, 30, 15, 15) ->> 'reason' like '%add up to 110%', 'The four weights add up to 100');
create temp table run1 as select e ->> 'title' as year, e ->> 'detail' as d, e -> 'lines' as l, e ->> 'status' as st from jsonb_array_elements((select s -> 'rows' from jsonb_array_elements(fd_s('Capital plan') -> 'sections') s where s ->> 'title' = 'Year by year')) e;
select t_ok((select count(*) from run1) = 5 and not exists (select 1 from run1 where st like 'Over%'), 'Five years are planned and none spends more than it has');
select t_ok((select l::text like '%Bus and parent drives%Picked by hand%' from run1 order by year limit 1), 'A pick by hand is in its year, with its reason');
select t_ok(jsonb_array_length((select s -> 'rows' from jsonb_array_elements(fd_s('Capital plan') -> 'sections') s where s ->> 'title' = 'Left out')) >= 1, 'What the money does not cover is shown');
select t_ok(fd_find(fd_s('Capital plan'), 'Six classrooms to take the place of portables (synthetic)') ->> 'status' = 'It does not fit the money', 'and says why');
select id as six from facility_needs where title like 'Six classrooms%' \gset
select t_ok(not t_allowed(pick_plan_need(:'pl', :'six', fiscal_year() + 1)) and not t_allowed(pick_plan_need(:'pl', :'six', fiscal_year() + 9, 'Too far off')), 'A pick needs a reason and a year in the plan');
select pick_plan_need(:'pl', :'six', fiscal_year() + 1, 'Portables fail inspection');
select t_ok(jsonb_path_exists(fd_s('Capital plan'), '$.sections[*].rows[*] ? (@.status starts with "Over by")'), 'Picking more than the money covers is allowed, and says how much over it is');
select pick_plan_need(:'pl', :'six', null, 'Wait for a bond');
select t_ok(fd_find(fd_s('Capital plan'), 'Six classrooms to take the place of portables (synthetic)') ->> 'status' = 'Left out by hand', 'A need can be left out by hand');
select t_ok(t_allowed(share_capital_plan(:'pl')), 'The director shares it');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); select need as nd from _cp_run(:'pl') where fiscal_year is not null limit 1 \gset
select title as was from _cp_needs(:'pl') where id = :'nd' \gset
update facility_needs set title = 'Renamed after sharing', safety = 0, cost = 1 where id = :'nd';
select t_ok((select title = :'was' from _cp_needs(:'pl') where id = :'nd') and fd_s('Capital plan', :'pl')::text like '%' || :'was' || '%', 'and it keeps each need as it was that day, whatever changes later');
update facility_needs set title = :'was' where id = :'nd'; set role authenticated;
select t_ok(not t_allowed(set_plan_money(:'pl', fiscal_year() + 1, 9, 'x y z')) and not t_allowed(pick_plan_need(:'pl', :'six', null, 'Again please')), 'and then it does not change');
select fd_as('pm_manager');
select t_ok(not t_allowed(share_capital_plan(:'pl')), 'A project manager does not share a plan');
select fd_as('wo_tech');
select t_ok(fd_s('Capital plan') ->> 'allowed' = 'false' and (select count(*) from facility_needs) = 0 and not t_allowed(find_facility_needs()), 'Someone outside Construction sees and changes nothing');
select fd_as('supt_projects');
select t_ok(fd_s('Capital plan') ->> 'allowed' = 'true' and not jsonb_path_exists(fd_s('Capital plan'), '$.**.actions[*]') and not jsonb_path_exists(fd_s('Closeout'), '$.**.actions[*]') and not jsonb_path_exists(fd_s('Schedule'), '$.**.actions[*]') and not jsonb_path_exists(fd_s('Facility plan'), '$.**.actions[*]') and not jsonb_path_exists(fd_s('Project cash'), '$.**.actions[*]'), 'The superintendent reads all five and changes nothing');

-- ===== 3. The facility plan =====
select fd_as('pm_director');
select t_ok(fd_s('Facility plan') -> 'tiles' -> 0 ->> 'value' = '4 of 7', 'The report says how many of the seven parts are on file');
select t_ok(not jsonb_path_exists(fd_s('Facility plan'), '$.** ? (@ like_regex "compl(y|ies|iant)" flag "i")') and fd_s('Facility plan') ->> 'note' like '%does not say whether%', 'and never says a plan complies');
select save_facility_plan_part('safety', 'Every campus had its yearly check. Two doors at Lakeview are open findings.', fd_today());
select t_ok(fd_s('Facility plan') -> 'tiles' -> 0 ->> 'value' = '5 of 7', 'Writing a part fills it');
select record_plan_presentation(fd_today(), null);
select t_ok((select cardinality(missing) = 2 from facility_plan_presentations order by recorded_at desc limit 1), 'What was missing the day the Board saw it is kept');
select t_ok(fd_find(fd_s('Facility plan'), 'Pecan Grove Elementary (demo)') is not null and jsonb_path_exists(fd_s('Facility plan'), '$.sections[*].rows[*] ? (@.status like_regex "10[0-9]% full")'), 'A campus over its capacity shows');

-- ===== 4. Project cash =====
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not exists (select 1 from capital_projects c join lateral (select sum(amount) a from project_budget where project = c.id) b on true join lateral (select coalesce(sum(amount), 0) a from project_actuals where project = c.id) x on true
  where c.phase <> 'Complete' and abs((select sum(amount) from _project_cash(120) q where q.project = c.id) - greatest(0, b.a - x.a)) > 40), 'What is left of each budget is spread, all of it and no more');
set role authenticated; select fd_as('pm_manager');
select save_project_cash('CP-DEMO1', fd_today(), 1000000);
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select amount = 1000000 and by_hand from _project_cash(1) where project = 'CP-DEMO1') and abs((select sum(amount) from _project_cash(120) where project = 'CP-DEMO1') - (select (select sum(amount) from project_budget where project = 'CP-DEMO1') - (select sum(amount) from project_actuals where project = 'CP-DEMO1'))) < 40, 'A month typed by hand holds, and the rest is spread over the others');
set role authenticated;

-- ===== 5. Schedules =====
select fd_as('pm_manager');
select t_ok((select tasks = 20 from schedule_loads where current) and (select count(*) from schedule_loads) = 2, 'A Microsoft Project file is read, and the one before it is kept');
select t_ok(fd_find(fd_s('Schedule'), 'Students move into wing A') -> 'facts' -> 1 ->> 1 = '24 days later' and fd_s('Schedule') -> 'tiles' -> 1 ->> 'detail' like '%past it', 'What moved is said in days, and so is a finish past the project''s own');
select t_ok(jsonb_array_length(fd_s('Schedule') -> 'chart' -> 'bars') between 5 and 24, 'The dates that matter are drawn');
select t_ok(load_schedule('CP-DEMO1', fd_today() - 30, repeat('x', 60)) ->> 'reason' like '%newer schedule%', 'Schedules are loaded oldest first');
select t_ok(load_schedule('CP-DEMO3', fd_today(), repeat('not a schedule ', 9)) ->> 'reason' like '%Save As, then XML%' and load_schedule('CP-DEMO3', fd_today(), '<Project>' || repeat('x', 60)) ->> 'reason' like '%not a whole XML%' and not exists (select 1 from schedule_loads where project = 'CP-DEMO3'), 'A file that is not a schedule is refused in words a person can act on, and leaves nothing behind');
select E'ERMHDR\t19.12\n%T\tTASK\n%F\ttask_id\ttask_code\ttask_name\ttask_type\tstatus_code\tphys_complete_pct\ttarget_start_date\ttarget_end_date\tearly_start_date\tearly_end_date\tact_start_date\tact_end_date\ttotal_float_hr_cnt\n'
  || E'%R\t11\tA100\tTear off the old roof\tTT_Task\tTK_Active\t40\t2027-01-04 08:00\t2027-02-05 17:00\t2027-01-11 08:00\t2027-02-19 17:00\t\t\t0\n%R\t12\tA200\tRoof is dry\tTT_FinMile\tTK_NotStart\t0\t2027-03-01 08:00\t2027-03-01 17:00\t2027-03-15 08:00\t2027-03-15 17:00\t\t\t0\n%T\tTASKPRED\n%F\ttask_pred_id\ttask_id\tpred_task_id\n%R\t1\t12\t11\n%E' as xer \gset
select t_ok(t_allowed(load_schedule('CP-DEMO3', fd_today(), :'xer', 'roof.xer')) , 'A Primavera P6 file is read');
select t_ok((select ends = '2027-03-15' and base_ends is null and milestone and critical and after = '{11}' from schedule_tasks where name = 'Roof is dry'), 'with its dates and what comes before it; the first file loaded is what later ones are measured against');
reset role;
select t_ok((select array_agg(done_pct order by sort) = array[50, 25, 60, null]::numeric[] from _read_schedule(E'ERMHDR\t19.12\n%T\tTASK\n%F\ttask_id\ttask_name\ttask_type\tstatus_code\tcomplete_pct_type\tphys_complete_pct\ttarget_drtn_hr_cnt\tremain_drtn_hr_cnt\tact_work_qty\tremain_work_qty\ttarget_end_date\n'
  || E'%R\t1\tA\tTT_Task\tTK_Active\tCP_Drtn\t0\t80\t40\t0\t0\t2027-03-01 08:00\n%R\t2\tB\tTT_Task\tTK_Active\tCP_Units\t0\t80\t80\t10\t30\t2027-03-01 08:00\n%R\t3\tC\tTT_Task\tTK_Active\tCP_Phys\t60\t80\t80\t0\t0\t2027-03-01 08:00\n%R\t4\tD\tTT_Task\tTK_Active\tCP_Units\t0\t80\t80\t0\t0\t2027-03-01 08:00\n%E')), 'P6 keeps progress three ways, and each is read the way its task says; one with nothing to go by shows none');
set role authenticated;
select t_ok(jsonb_array_length((select s -> 'rows' from jsonb_array_elements(shared_screen('projects', 'Schedule', 'CP-DEMO1', 'wing b', true) -> 'sections') s limit 1)) >= 3, 'A task is found by its words');
select fd_as('wo_tech');
select t_ok(not t_allowed(load_schedule('CP-DEMO1', fd_today(), :'xer')) and (select count(*) from schedule_tasks) = 0, 'Someone outside Construction loads and sees none');

-- ===== 6. Closeout, and equipment that reaches Maintenance =====
select fd_as('pm_manager');
select t_ok(not t_allowed(start_closeout('CP-DEMO4')), 'A project has one closeout list');
select id as wi from closeout_items where title = 'Equipment warranties' and project = 'CP-DEMO4' \gset
select t_ok(decide_closeout_item(:'wi', 'Accepted') ->> 'reason' like '%warranty starts%', 'A warranty is accepted with its days');
select t_ok(not t_allowed(decide_closeout_item(:'wi', 'Not needed')), 'What is not needed says why');
select t_ok(hand_over_equipment('CP-DEMO4') ->> 'reason' like 'CAM-UPS-1 needs the day%', 'Equipment is not handed over without its dates');
select t_ok((select count(*) from handover_equipment where status = 'Listed') = 3, 'and then none of it is');
select save_handover_equipment('CP-DEMO4', 'CAM-UPS-1', 'Battery backup for the recorder (synthetic)', null, 'Electrical', null, null, null, fd_today() - 300, 5, 2100, 180) ;
select hand_over_equipment('CP-DEMO4') ->> 'sent' as sent \gset
select t_ok(:'sent' = '3', 'With them, all three are handed over');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select count(*) from records r join asset_details d on d.asset = r.id where r.key like 'CAM-%' and r.owner_stack = 'facilities' and d.source like 'Handed over%' and d.next_pm >= current_date - 1 and d.pm_interval_days > 0) = 3, 'and Maintenance has each one, with its preventive work, from the event');
set role authenticated; select fd_as('pm_manager');
select t_ok(save_handover_equipment('CP-DEMO4', 'CAM-SRV-1', 'Another one') ->> 'reason' like '%already has equipment tagged%', 'A tag Maintenance has is not used twice');
reset role;
select t_ok(capital_equipment_row('{"project":"CP-DEMO3","tag":"RF-1","name":"Roof hatch","campus":"NOPE"}') ->> 'reason' like '%no campus or building NOPE%' and t_allowed(capital_equipment_row('{"project":"CP-DEMO3","tag":"RF-1","name":"Roof hatch","campus":"Cypress Creek Elementary (demo)"}')), 'A contractor''s list loads by campus code or name, and says which row is wrong');
set role authenticated;
select t_ok(fd_find(fd_s('Closeout', 'CP-DEMO4'), 'General warranty') is not null and exists (select 1 from closeout_items where title = 'General warranty' and project = 'CP-DEMO4' and warranty_ends - fd_today() between 1 and 60), 'A warranty that ends within 60 days');
select fd_as((select key from demo_personas p join capital_projects c on c.manager = p.person where c.id = 'CP-DEMO4' limit 1));
select t_ok(my_work()::text like '%General warranty ends soon%' and my_work()::text like '%Check Operation and maintenance manuals%', 'is on the project manager''s to-do list, with what waits for a check');

-- ===== 7. The contractor's side of closeout =====
select fd_as('pm_director');
select id as cc from construction_contracts where project = 'CP-DEMO1' and kind = 'Construction' order by id limit 1 \gset
select t_ok((select count(*) from closeout_items where project = 'CP-DEMO1' and cc = :'cc') = 15, 'The list starts on the construction contract');
select fd_con('c1');
select link_contractor_account('demo');
select accept_contractor_terms('demo');
select t_ok(jsonb_array_length(contractor_screen('demo', :'cc', 'Closeout') -> 'sections' -> 0 -> 'rows') = 15 and not (contractor_screen('demo', :'cc', 'Closeout')::text like '%decide_closeout_item%'), 'The firm sees what it owes and decides none of it');
select t_ok((select count(*) from closeout_items) = 0 and (select count(*) from facility_needs) = 0 and (select count(*) from schedule_loads) = 0, 'and reads none of the district''s own records');
reset role;
select t_ok(true, 'Capital plan, facility plan, project cash, schedules and closeout hold');
