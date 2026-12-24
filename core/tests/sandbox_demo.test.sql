-- Private demo sandboxes: each visitor gets their own copy of the demo district, and nobody sees anyone else's changes.
\i supabase/seed/demo.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set ANA '00000000-0000-0000-0000-0000000000f1'
\set BEN '00000000-0000-0000-0000-0000000000f2'
insert into auth.users (id, is_anonymous) values (:'ANA', true), (:'BEN', true);
select count(*) as tpl_wos from work_orders where org_id = :'TPL' \gset
select count(*) as tpl_rows from audit_log where org_id = :'TPL' \gset

-- ===== Ana opens the Work Order Stack =====
set role authenticated;
select set_config('request.jwt.claim.sub', '', false);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);
select start_demo('wo_director') as s1 \gset
select t_ok((:'s1'::jsonb ->> 'allowed')::boolean and (:'s1'::jsonb ->> 'new_sandbox')::boolean, 'Opening a stack makes the visitor a private sandbox');
select :'s1'::jsonb ->> 'sandbox' as ana_box \gset
select t_ok(current_org() = :'ana_box' and current_org() <> :'TPL', 'Ana works in her sandbox, not the shared demo district');
select t_ok(whoami() -> 'person' ->> 'name' = 'Demo Maintenance Director' and whoami() -> 'org' ->> 'kind' = 'sandbox', 'She is the demo Director of Maintenance there');
select t_ok((select count(*) from work_orders) = :tpl_wos, 'Her sandbox starts with every work order from the demo district');
select (create_work_order('Ana''s leaking sink', 'Drips all day', 'RBE', null, 'Medium', 'Teacher', 'Web form', null, 'Plumbing')) ->> 'id' as ana_wo \gset
select t_ok(exists (select 1 from work_orders where id = :'ana_wo'), 'She submits a work order');

-- Switching roles keeps the same sandbox
select start_demo('bo_ap_manager') as s2 \gset
select t_ok(:'s2'::jsonb ->> 'sandbox' = :'ana_box' and not (:'s2'::jsonb ->> 'new_sandbox')::boolean, 'Switching roles keeps her sandbox');
select t_ok(whoami() ->> 'stack' = 'business_office' and (select count(*) from budget_status) >= 6, 'The AP Manager sees the budget in her sandbox');
select start_demo('wo_director');

-- ===== Ben, at the same time =====
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","is_anonymous":true}', false);
select start_demo('wo_director') as s3 \gset
select :'s3'::jsonb ->> 'sandbox' as ben_box \gset
select t_ok(:'ben_box' <> :'ana_box', 'Another visitor gets a different sandbox');
select t_ok(not exists (select 1 from work_orders where title = 'Ana''s leaking sink'), 'Ben can''t see Ana''s work order');
select t_ok((select count(*) from work_orders) = :tpl_wos, 'Ben starts from the untouched demo district');

-- ===== The shared demo district never changes =====
reset role;
select t_ok((select count(*) from work_orders where org_id = :'TPL') = :tpl_wos
            and not exists (select 1 from work_orders where org_id = :'TPL' and title = 'Ana''s leaking sink'), 'The shared demo district is untouched');
select t_ok((select count(*) from audit_log where org_id = :'TPL') = :tpl_rows, 'Nothing was written to the demo district''s audit log');

-- Every sandbox is a full, consistent copy: same row counts in every district table, and its own audit chain
select t_ok(not exists (
  select 1 from (values ('people'), ('records'), ('requisitions'), ('purchase_orders'), ('invoices'), ('payment_runs'), ('ledger'),
                        ('venues'), ('reservations'), ('rental_orgs'), ('capital_projects'), ('construction_contracts'),
                        ('change_orders'), ('pay_apps'), ('rfis'), ('submittals'), ('inspections'), ('settings'), ('org_units')) v(t)
   where (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I where org_id = %L', v.t, :'TPL'), false, true, '')))[1]::text
      <> (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I where org_id = %L', v.t, :'ben_box'), false, true, '')))[1]::text),
  'A sandbox has every row of the demo district');
select t_ok(not exists (select 1 from requisitions r join purchase_orders p on p.requisition = r.id
                         where r.org_id = :'ben_box' and p.org_id <> :'ben_box'), 'Copied records point at the sandbox''s own copies');
select set_config('request.jwt.claims', '', false);
select set_config('k12.org', :'ben_box', false);
select t_ok((select ok and rows_checked >= :tpl_rows from verify_audit_chain()), 'The sandbox''s audit chain verifies');
select t_ok((public_bond_dashboard()) ->> 'enabled' = 'true', 'The sandbox has its own public bond dashboard');
select set_config('k12.org', '', false);

-- Dates move forward with the calendar by whole weeks: a demo made 10 days ago moves 7, so a Monday stays a Monday
update organizations set seeded_at = seeded_at - interval '10 days' where id = :'TPL';
insert into auth.users (id, is_anonymous) values ('00000000-0000-0000-0000-0000000000f3', true);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f3","is_anonymous":true}', false);
select (start_demo('pm_director')) ->> 'sandbox' as cal_box \gset
reset role;
select t_ok((select max(due_at) from work_orders where org_id = :'cal_box') - (select max(due_at) from work_orders where org_id = :'TPL')
            = interval '7 days', 'Sandbox dates move forward by whole weeks, so workdays and workweeks keep their weekdays');
select t_ok((select max(created_at) from work_orders where org_id = :'cal_box') <= now(), 'and nothing that has happened is moved past today (0720)');

-- ===== A renter in a sandbox =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","is_anonymous":true}', false);
select start_demo('fr_renter');
select t_ok(whoami() -> 'renter_org' ->> 'name' = 'Demo Soccer Club (synthetic)' and current_org() = :'ben_box', 'The demo renter is the sandbox''s copy of the club');
select t_ok(((request_reservation((select v.id from venues v where v.name = 'Main gym' limit 1), 'Ben''s practice', date_trunc('day', now()) + interval '41 days 10 hours',
             date_trunc('day', now()) + interval '41 days 12 hours', 25)) -> 'dates' -> 0 ->> 'created')::boolean, 'The renter books a gym in the sandbox');

-- ===== Starting over, and expiry =====
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);
select t_ok(t_allowed(reset_sandbox()), 'Ana throws her sandbox away');
reset role;
-- It closes at once and is deleted by the job a few minutes later (0563)
select t_ok(not exists (select 1 from org_members where org_id = :'ana_box'), 'Nobody can open it any more');
update organizations set expires_at = now() - interval '3 minutes' where id = :'ana_box';
select t_ok(ops.clear_demo_copy() = 'cleared one', 'The job deletes it');
select t_ok(not exists (select 1 from organizations where id = :'ana_box') and not exists (select 1 from work_orders where org_id = :'ana_box')
            and not exists (select 1 from audit_log where org_id = :'ana_box'), 'Everything in it is gone');
select t_ok((select count(*) from work_orders where org_id = :'TPL') = :tpl_wos, 'The demo district is still there');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);
select t_ok(((start_demo('wo_director')) ->> 'new_sandbox')::boolean and not exists (select 1 from work_orders where title = 'Ana''s leaking sink'),
            'Her next stack starts a fresh copy');
reset role;
select set_config('request.jwt.claims', '', false);
update organizations set expires_at = now() - interval '1 minute' where id = :'ben_box';
select sweep_all_organizations() ->> '_sandboxes_removed' as removed \gset
select t_ok(:removed = 1 and not exists (select 1 from organizations where id = :'ben_box'), 'The hourly sweep removes expired sandboxes');
select t_ok(exists (select 1 from organizations where id = :'TPL'), 'and never the demo district');

-- Visitors can't call the copier or reach the shared district directly
set role authenticated;
do $$ begin
  perform _clone_org('a0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', '0 days');
  raise exception 'FAIL - a visitor ran the copier';
exception when insufficient_privilege then raise notice 'ok - Only the server copies organizations';
end $$;
reset role;

-- ===== Re-running the demo seed touches only the demo district, never a sandbox =====
-- (The SQL editor's role owns the tables, so the seed itself must stay behind the wall.)
select set_config('request.jwt.claim.sub', '', false);
select set_config('request.jwt.claims', '', false);
create temp table outside_before as
  select org_id, key, value from settings where org_id <> 'a0000000-0000-0000-0000-000000000001';
select count(*) as assets_before from asset_details \gset
\i supabase/seed/demo.sql
select t_ok(not exists (select 1 from outside_before b join settings s using (org_id, key) where s.value is distinct from b.value)
            and (select count(*) from asset_details) = :assets_before,
            'Running the demo seed again changes nothing in the sandboxes');
