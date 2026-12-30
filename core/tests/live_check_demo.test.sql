-- A copy of the demo district names its own bills, orders and runs, whichever way a table names them (0732).
-- Every seed file the loader names is loaded, so a new sample or a new column that names a record by its number is checked too.
-- Run: core/tests/run.sh core/tests/live_check_demo.test.sql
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
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_signature_todos.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql
\i supabase/seed/demo_work_orders.sql
\i supabase/seed/demo_tickets.sql
\i supabase/seed/demo_facility_rentals_screens.sql
\i supabase/seed/demo_contracts.sql
\i supabase/seed/demo_time_off.sql
\i supabase/seed/demo_time_pay.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_architects.sql
\i supabase/seed/demo_help_desk.sql
\i supabase/seed/demo_board_desk.sql
\i supabase/seed/demo_grants_plans.sql
\i supabase/seed/demo_attendance_follow_up.sql
\i supabase/seed/demo_assets_checks.sql
\i supabase/seed/demo_records_release.sql
\i supabase/seed/demo_rentals_transfers.sql
\i supabase/seed/demo_counsel.sql
\i supabase/seed/demo_forms.sql
\i supabase/seed/demo_checkout.sql
\i supabase/seed/demo_order_lines.sql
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
\i supabase/seed/demo_district_tests.sql
\i supabase/seed/demo_young_children.sql
\i supabase/seed/demo_outside_tools.sql
\i supabase/seed/demo_benefits.sql
\i supabase/seed/demo_vendors.sql
\i supabase/seed/demo_record_notice.sql
\i supabase/seed/demo_repairs.sql
\i supabase/seed/demo_new_hires.sql
\i supabase/seed/demo_day_times.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set BOX 'b0000000-0000-0000-0000-000000000732'
\set loader `grep -o "demo[a-z_]*\.sql" scripts/load-demo.sh | sort -u | tr '\n' ' '`
\set here `grep -o "^.i supabase/seed/demo[a-z_]*\.sql" core/tests/live_check_demo.test.sql | sed 's#.*/##' | sort -u | tr '\n' ' '`
select t_ok(:'loader' = :'here' and length(:'loader') > 100, 'Every seed file the loader names is loaded here');
insert into organizations (id, name, slug, kind, terms_accepted_at, seeded_at) select :'BOX', name, 'sandbox-0732', 'sandbox', now(), now() from organizations where id = :'TPL';
insert into org_stacks (org_id, stack_id) select :'BOX', stack_id from org_stacks where org_id = :'TPL';
select set_config('k12.org', :'BOX', false);
select t_ok(_clone_org(:'TPL', :'BOX', interval '21 days') > 5000, 'The demo district is copied, 21 days on');

-- Ids like AP-7100: every table whose key is one, with the district it is in
create temp table ids (tbl text, id text, org uuid);
create temp table stray (col text, n int, example text);
do $$ declare r record; begin
  for r in select c.relname t, x.attname k from pg_constraint o join pg_class c on c.oid = o.conrelid join pg_attribute x on x.attrelid = c.oid and x.attnum = o.conkey[1] join pg_attrdef d on d.adrelid = c.oid and d.adnum = x.attnum
            where c.relnamespace = 'public'::regnamespace and o.contype = 'p' and array_length(o.conkey, 1) = 1 and x.atttypid = 'text'::regtype
              and exists (select 1 from pg_attribute y where y.attrelid = c.oid and y.attname = 'org_id' and not y.attisdropped) loop
    execute format('insert into ids select %L, %I, org_id from %I where org_id in (%L, %L)', r.t, r.k, r.t, 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000732');
  end loop;
  create index on ids (id); analyze ids;
  -- each text column of the copy that holds, whole, a number that only the original has
  for r in select c.relname t, x.attname k from pg_class c join pg_attribute x on x.attrelid = c.oid
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and x.attnum > 0 and not x.attisdropped and x.atttypid = 'text'::regtype
              and exists (select 1 from pg_attribute y where y.attrelid = c.oid and y.attname = 'org_id' and not y.attisdropped) loop
    execute format('insert into stray select %L, count(*), min(q.%2$I) from %3$I q where q.org_id = ''b0000000-0000-0000-0000-000000000732'' and exists (select 1 from ids i where i.id = q.%2$I and i.org = ''a0000000-0000-0000-0000-000000000001'') having count(*) > 0', r.t || '.' || r.k, r.k, r.t);
  end loop;
end $$;
select t_ok((select count(*) > 200 from ids where org = :'BOX'), 'The copy has numbers of its own');
select 'names the original: ' || col || ' ' || n || ' ' || example from stray order by 1;
-- The history is kept as it was written, a vendor's own invoice number is the vendor's, and a coding rule's key only looks like one
select t_ok(not exists (select 1 from stray where col not in ('audit_log.detail', 'invoices.invoice_no', 'coding_rules.id')), 'No other column of the copy names a record of the original');

select t_ok((select count(*) = 9 and bool_and(i.id is not null and u.id is not null) from payments p left join invoices i on i.id = p.invoice and i.org_id = p.org_id left join payment_runs u on u.id = p.run and u.org_id = p.org_id where p.org_id = :'BOX'),
            'Each payment in the copy has its bill and its run');
select t_ok((select count(*) from _open_orders_at_year_end(fiscal_year())) > 0, 'and the orders still open at year end are found');
select t_ok((select total from payment_runs where org_id = :'TPL' and id = 'RUN-DEMO-OLD') = (select sum(amount) from payments where org_id = :'TPL' and run = 'RUN-DEMO-OLD'), 'The old run''s total is what it paid');
select t_ok((select max(month) from cash_months where org_id = :'BOX') = (select max(month) from cash_months where org_id = :'TPL'), 'Three weeks on, no month that is over has moved to the month that isn''t');
