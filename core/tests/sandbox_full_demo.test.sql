-- The shared demo (0730) holds the whole demo district, not only its first seed file, and still starts over weeks after seeding.
-- Starting it over copies every district table and moves every date forward by the whole weeks since the district was seeded, so
-- a seed row that copies cleanly on the day it is loaded can still stop every later visitor (0180).
-- Run: core/tests/run.sh core/tests/sandbox_full_demo.test.sql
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
\i supabase/seed/demo_record_notice.sql
\i supabase/seed/demo_repairs.sql
\i supabase/seed/demo_new_hires.sql
\i supabase/seed/demo_day_times.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
select t_ok((select count(*) from energy_budgets where org_id = :'TPL') > 0 and (select count(*) from legal_holds where org_id = :'TPL' and matter_type = 'public_information_request') > 0,
            'The demo district has monthly budgets and public information holds, the rows that stopped the copy');
-- The seed files loaded here are the ones scripts/load-demo.sh loads.
\set loader `grep -o "demo[a-z_]*\.sql" scripts/load-demo.sh | sort -u | tr '\n' ' '`
\set here `grep -o "^.i supabase/seed/demo[a-z_]*\.sql" core/tests/sandbox_full_demo.test.sql | sed 's#.*/##' | sort -u | tr '\n' ' '`
select t_ok(:'loader' = :'here' and length(:'loader') > 100, 'Every seed file the loader names is loaded here');

create temp table officer_checks (box uuid, refusal text);
create function pg_temp.visit(p_user uuid, p_days int) returns uuid language plpgsql as $$
declare r jsonb;
begin
  reset role;
  update organizations set seeded_at = now() - make_interval(days => p_days) where id = 'a0000000-0000-0000-0000-000000000001';
  insert into auth.users (id, is_anonymous) values (p_user, true);
  perform set_config('request.jwt.claims', '', false);
  perform ops.reset_demo();
  set role authenticated;
  perform set_config('request.jwt.claim.sub', '', false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'is_anonymous', true)::text, false);
  r := start_demo('wo_director');
  if not (r ->> 'allowed')::boolean or not (r ->> 'shared')::boolean then raise exception 'no demo: %', r; end if;
  reset role;
  -- still inside this visitor's sandbox: can the Public Information Officer open the office? (0182)
  insert into officer_checks select (r ->> 'sandbox')::uuid, check_authority(p.id, 'pir.view', 'public_information_office', null, null)
    from people p where p.org_id = (r ->> 'sandbox')::uuid and p.template_id = (select person from demo_personas where key = 'pio');
  return (r ->> 'sandbox')::uuid;
end $$;
create function pg_temp.same(p_table text, p_box uuid) returns boolean language plpgsql as $$
declare a bigint; b bigint;
begin
  execute format('select count(*) from %I where org_id = $1', p_table) into a using 'a0000000-0000-0000-0000-000000000001'::uuid;
  execute format('select count(*) from %I where org_id = $1', p_table) into b using p_box;
  return a = b and a > 0;
end $$;

select pg_temp.visit('00000000-0000-0000-0000-0000000000a0', 0) as box0 \gset
select t_ok(pg_temp.same('energy_budgets', :'box0') and pg_temp.same('legal_holds', :'box0') and pg_temp.same('tasks', :'box0') and pg_temp.same('pir_requests', :'box0')
        and pg_temp.same('pir_found', :'box0') and pg_temp.same('pir_reviews', :'box0') and pg_temp.same('work_orders', :'box0'),
            'On the day it is seeded, a sandbox holds every row of the whole demo district');
-- Making the shared demo leaves out every table's own rules but the ones that give a copy fresh values (0730). It must come out as
-- the original does, table by table, and with a rule that was forgotten a token would be there twice.
create function pg_temp.short(p_box uuid) returns table (says text) language plpgsql as $$
declare t regclass; a bigint; b bigint; begin
  for t in select k.oid::regclass from pg_class k join pg_attribute x on x.attrelid = k.oid and x.attname = 'org_id' and not x.attisdropped where k.relnamespace = 'public'::regnamespace and k.relkind = 'r'
              and k.relname not in ('org_members', 'user_org', 'org_stacks', 'import_batches', 'renter_accounts', 'wo_drafts', 'demo_sessions') loop
    execute format('select count(*) filter (where org_id = $1), count(*) filter (where org_id = $2) from %s', t) into a, b using 'a0000000-0000-0000-0000-000000000001'::uuid, p_box;
    if a <> b then says := format('%s %s, not %s', t, b, a); return next; end if;
  end loop; end $$;
select t_ok(count(*) = 0, 'On that day every table of it has as many rows as the original: ' || coalesce(string_agg(says, '; '), 'all')) from pg_temp.short(:'box0');
select t_ok((select count(*) = count(distinct hold_no) from legal_holds where org_id = :'box0')
        and not exists (select 1 from legal_holds h where h.org_id = :'box0' and h.source_task is not null and not exists (select 1 from tasks t where t.org_id = :'box0' and t.id = h.source_task))
        -- a hold counsel placed belongs to no task (demo_board_desk.sql)
        and (select count(*) from legal_holds where org_id = :'box0' and source_task is null) = (select count(*) from legal_holds where org_id = :'TPL' and source_task is null),
            'Each copied hold keeps its number and points at the copied task: copying a task places no second hold');

-- A form names its classes inside its own settings (0376): the copy points them at the copied classes
select set_config('k12.org', :'box0', false);
select t_ok(pg_temp.same('form_answers', :'box0') and (select count(*) from form_versions v, _form_students(v) s where v.org_id = :'box0' and v.title like 'Grade 3 science%') = 12
        and not exists (select 1 from forms f where f.org_id = :'box0' and f.live is not null and not exists (select 1 from form_versions v where v.id = f.live and v.org_id = :'box0')),
            'A copied form still asks the same class, and its version is the copy''s own');
select set_config('k12.org', '', false);

select pg_temp.visit('00000000-0000-0000-0000-0000000000a6', 6) as box6 \gset
select pg_temp.visit('00000000-0000-0000-0000-0000000000a9', 45) as box45 \gset
select pg_temp.visit('00000000-0000-0000-0000-0000000000af', 200) as box200 \gset
select t_ok(pg_temp.same('energy_budgets', :'box6') and pg_temp.same('energy_budgets', :'box45') and pg_temp.same('energy_budgets', :'box200') and pg_temp.same('legal_holds', :'box200')
        and pg_temp.same('pir_requests', :'box45'), 'Six, 45 and 200 days after seeding, a sandbox still opens with every row');
select t_ok(not exists (select 1 from energy_budgets where org_id in (:'box6', :'box45', :'box200') and extract(day from month) <> 1)
        and (select min(month) from energy_budgets where org_id = :'box6') = (select min(month) from energy_budgets where org_id = :'TPL')
        and (select min(month) from energy_budgets where org_id = :'box45') = (select (min(month) + interval '1 month')::date from energy_budgets where org_id = :'TPL')
        and (select min(month) from energy_budgets where org_id = :'box200') = (select (min(month) + interval '6 months')::date from energy_budgets where org_id = :'TPL'),
            'A budget month stays the first of a month and moves by whole months: none after 6 days, one after 45, six after 200');
select t_ok((select max(lower(during)) from reservations where org_id = :'box6') = (select max(lower(during)) from reservations where org_id = :'TPL')
        and (select max(lower(during)) from reservations where org_id = :'box200') = (select max(lower(during)) + interval '196 days' from reservations where org_id = :'TPL'),
            'Every other date moves by the whole weeks that have fully passed since seeding (0185): none after 6 days, 28 weeks after 200');
select t_ok((select min(received_at) from pir_requests where org_id = :'box6') = (select min(received_at) from pir_requests where org_id = :'TPL')
        and (select max(received_at) from pir_requests where org_id = :'box200') <= now(), 'and a request that was received is never received in the future (0720)');
select t_ok(not exists (select 1 from pir_events where org_id = :'box6' and at > now()) and not exists (select 1 from pir_requests where org_id = :'box6' and received_at > now()),
            'Six days after seeding, nothing in the sandbox has happened in the future');
select t_ok((select count(*) from legal_holds where org_id = :'TPL') = (select count(*) from legal_holds where org_id = :'box200')
        and (select count(*) from audit_log where org_id = :'box200' and action = 'legal.hold.place') <= (select count(*) from audit_log where org_id = :'TPL' and action = 'legal.hold.place'),
            'No hold is placed, and none is logged as placed, by the copy');
-- A role in force in the demo district is in force in every sandbox (0182). The copy moves dates to the nearest whole week, which
-- can be more days than have passed since seeding: a role granted on seeding day then started "next week", and its persona was refused.
select t_ok((select count(*) from role_assignments a where a.org_id = :'TPL' and assignment_active(a)) > 40
        and (select bool_and((select count(*) from role_assignments a where a.org_id = b and assignment_active(a))
                           = (select count(*) from role_assignments a where a.org_id = :'TPL' and assignment_active(a)))
             from unnest(array[:'box0', :'box6', :'box45', :'box200']::uuid[]) b),
            'Zero, 6, 45 and 200 days after seeding, every role in force in the demo district is in force in the sandbox');
select t_ok((select count(*) = 4 and count(refusal) = 0 from officer_checks),
            'The Public Information Officer can open the Public Information Office in each of those sandboxes');
-- The model on the device (the App's assistant bar, app/me/gemma.js): the demo district approved it. The approval
-- carries the date of the vendor approval before it and a higher version number, so the copy moves both by the same
-- weeks and the newer list is the one in force wherever the older one is. (This test seeds today and then says the
-- district is 200 days old, so in the later sandboxes both dates are still ahead; what matters there is the order.)
select t_ok((select bool_and(coalesce((select v.value from legal_config_values v join legal_config_versions c on c.id = v.version_id
                               where c.org_id = b and v.setting_key = 'ai.approved_vendors' and c.status = 'approved'
                               order by c.effective_date desc, c.version desc limit 1) ?& array['Anthropic', 'Gemma on this device'], false)
                         and exists (select 1 from ai_vendors a where a.org_id = b and a.name = 'Gemma on this device' and a.district_hosted and not a.blocked))
               from unnest(array[:'TPL', :'box0', :'box6', :'box45', :'box200']::uuid[]) b),
            'The demo district and each of those sandboxes list the model on the device as approved, beside the vendor approved before it');
update organizations set seeded_at = now() - interval '6 days' where id = :'TPL';
select ops.reset_demo() \g /dev/null
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a6","is_anonymous":true}', false) \g /dev/null
set role authenticated;
select t_ok(current_org() = (select id from organizations where shared) and t_allowed(ai_check('Gemma on this device', 'functiongemma-270m-it', 'classification_suggestions', 'suggest', '{}'))
        and t_allowed(ai_check('Gemma on this device', 'functiongemma-270m-it', 'classification_suggestions', 'download', '{}'))
        and t_allowed(ai_check('Anthropic', 'claude', 'drafting', 'draft', '{}'))
        and not t_allowed(ai_check('Some other model', 'x', 'classification_suggestions', 'suggest', '{}')),
            'A staff member in a sandbox may use the model on the device and the vendor approved before it, and no vendor the district has not approved');
reset role;
-- The copy takes longer than a signed-in call is normally allowed on the hosted database (0181).
select t_ok(exists (select 1 from pg_proc p, unnest(p.proconfig) c where p.oid = 'start_demo(text)'::regprocedure and c like 'statement_timeout=%'),
            'Opening the demo carries its own time limit, for the one visitor who comes before the first copy is made');

-- The shared demo refuses personal details (0731). Nothing the made-up district already says is one of them: a visitor who
-- opens a sample, changes a word and saves it is never refused for the rest.
create function pg_temp.refused() returns table (tbl text, kind text, words text) language plpgsql as $$
declare c record; begin
  for c in select t.oid::regclass as t, a.attname as col from pg_class t join pg_attribute a on a.attrelid = t.oid and not a.attisdropped and a.atttypid in ('text'::regtype, 'jsonb'::regtype)
            where t.relnamespace = 'public'::regnamespace and t.relkind = 'r' and exists (select 1 from pg_attribute o where o.attrelid = t.oid and o.attname = 'org_id' and not o.attisdropped) loop
    return query execute format('select %L::text, ops.found_in(l.val), left(l.val, 90) from (select distinct to_jsonb(%I) as j from %s where org_id = $1) x, ops.leaves(x.j) l where length(l.val) between 5 and 100000 and l.val !~ ''^data:'' and ops.found_in(l.val) is not null limit 2',
      c.t || '.' || c.col, c.col, c.t) using 'a0000000-0000-0000-0000-000000000001'::uuid;
  end loop; end $$;
select t_ok(count(*) = 0, 'Nothing the samples say would be refused: ' || coalesce(string_agg(concat_ws(' ', tbl, kind, words), '; '), 'nothing')) from pg_temp.refused();

-- Loading the demo again while visitors' sandboxes exist touches only the demo district (0184). The seed linked every
-- bank account to every cash account in the database, whichever district each belonged to, so the demo district came
-- to hold links to records inside sandboxes; every later sandbox copied them, and none of those sandboxes could be deleted.
reset role;
select set_config('request.jwt.claims', '', false) \g /dev/null
-- Every demo login the first load made must still be there after the second. demo.sql clears the logins it does not
-- list, so a seed that adds its logins only on the first load loses them: the Communications logins went that way on
-- the hosted demo.
create temp table logins_before as select key from demo_personas;
-- Court order effects have no key to conflict on, and the seed once added its three again on every load: the hosted
-- demo came to hold 48 rows for 3. Leave the demo district as those loads left it, and one sandbox too; the load below
-- must bring the demo district back to three and leave the sandbox as it is.
create temp table effects_first as select court_order, guardian, permission, effect, conditions, order_reference
  from court_order_effects where org_id = :'TPL';
insert into court_order_effects (court_order, guardian, permission, effect, conditions, order_reference, org_id)
select e.court_order, e.guardian, e.permission, e.effect, e.conditions, e.order_reference, e.org_id
  from court_order_effects e, generate_series(1, 15) where e.org_id in (:'TPL', :'box200');
create temp table effects_box as select id from court_order_effects where org_id = :'box200';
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
\i supabase/seed/demo_record_notice.sql
\i supabase/seed/demo_repairs.sql
\i supabase/seed/demo_new_hires.sql
\i supabase/seed/demo_day_times.sql
create function pg_temp.cross_org() returns table(child text, col text, parent text, n bigint) language plpgsql as $$
declare f record; k bigint;
begin
  for f in select c.conrelid::regclass as ch, a.attname as col, c.confrelid::regclass as pa, pa.attname as pcol
             from pg_constraint c
             join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
             join pg_attribute pa on pa.attrelid = c.confrelid and pa.attnum = c.confkey[1]
            where c.contype = 'f' and array_length(c.conkey, 1) = 1 and c.connamespace = 'public'::regnamespace
              and c.confrelid <> 'organizations'::regclass
              and exists (select 1 from pg_attribute x where x.attrelid = c.conrelid and x.attname = 'org_id' and not x.attisdropped)
              and exists (select 1 from pg_attribute x where x.attrelid = c.confrelid and x.attname = 'org_id' and not x.attisdropped) loop
    execute format('select count(*) from %s c join %s p on p.%I = c.%I where c.org_id <> p.org_id', f.ch, f.pa, f.pcol, f.col) into k;
    if k > 0 then child := f.ch::text; col := f.col; parent := f.pa::text; n := k; return next; end if;
  end loop;
end $$;
select t_ok((select count(*) from logins_before) > 60 and exists (select 1 from logins_before where key = 'comm_director')
        and not exists (select key from logins_before except select key from demo_personas),
            'After the demo is loaded again, every demo login is still there, the Communications ones included');
select t_ok((select count(*) from effects_first) = 3 and (select count(*) from court_order_effects where org_id = :'TPL') = 3
        and not exists (select court_order, guardian, permission, effect, conditions, order_reference from effects_first
                        except select court_order, guardian, permission, effect, conditions, order_reference
                                 from court_order_effects where org_id = :'TPL'),
            'After the demo is loaded again, its two court orders have their three effects once each, extra copies cleared');
select t_ok((select count(*) from effects_box) > 0
        and not exists (select id from effects_box except select id from court_order_effects where org_id = :'box200')
        and (select count(*) from court_order_effects where org_id = :'box200') = (select count(*) from effects_box),
            'Clearing the extra copies in the demo district leaves a visitor''s sandbox as it was');
select t_ok((select count(*) from bank_cash_accounts where org_id = :'TPL') > 0 and not exists (select 1 from pg_temp.cross_org()),
            'After the demo is loaded again beside four sandboxes, no row in any district points at a row in another');

-- A demo that has ended can be deleted (0183, 0730). A request's history only grows, but deleting the whole demo takes its history with it.
select t_ok((select count(*) from pir_events where org_id = :'box6') > 0 and (select expires_at <= now() from organizations where id = :'box6') and not exists (select 1 from org_members where org_id = :'box6'), 'A demo that another took the place of has ended, and nobody can open it');
update organizations set expires_at = now() - interval '1 hour' where id in (:'box6', :'box45');
update organizations set expires_at = now() where id in (:'box0', :'box200') and not shared;
select ops.clear_demo_copy() from generate_series(1, 2) \g /dev/null
select t_ok(not exists (select 1 from organizations where id in (:'box6', :'box45')) and not exists (select 1 from pir_events where org_id in (:'box6', :'box45'))
        and not exists (select 1 from pir_reviews where org_id in (:'box6', :'box45')) and not exists (select 1 from legal_holds where org_id in (:'box6', :'box45')), 'The job deletes them, history and all');
select t_ok((select count(*) from pir_events where org_id = :'TPL') > 0 and exists (select 1 from organizations where id = :'box200'),
            'The demo district and the other sandboxes are untouched');
do $$ begin
  begin delete from pir_events where org_id = 'a0000000-0000-0000-0000-000000000001'; raise exception 'history deleted';
  exception when check_violation then null; end;
  begin update pir_events set org_id = org_id where org_id = 'a0000000-0000-0000-0000-000000000001'; raise exception 'history edited';
  exception when check_violation then null; end;
end $$;
select t_ok(true, 'In a district that still exists, a request''s history can be neither edited nor removed');
