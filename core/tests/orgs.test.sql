-- Organizations: one database, many districts, and no district can see or change another's data.
-- District A is the test district (core/tests/seed.sql). District B is built here the way trusted server code builds one.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set A    'a0000000-0000-0000-0000-000000000001'
\set B    'b0000000-0000-0000-0000-00000000000b'
\set BEA  'b0000000-0000-0000-0000-0000000000b1'

-- ===== District B =====
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second');
select set_config('k12.org', :'B', false);
insert into auth.users (id, is_anonymous) values (:'BEA', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'BEA', :'BEA', 'Bea Architect', 'System Architect', 6);
insert into org_units (id, name, kind) values ('maintenance', 'Maintenance (District B)', 'department');
insert into settings (key, value, basis) values ('district_name', '"Second ISD (synthetic)"', 'Test');
insert into work_orders (title, priority) values ('District B leak', 'High') returning id as wob \gset
select write_audit('test.district_b', 'Allowed', 'District B row');
select set_config('k12.org', '', false);

-- ===== The wall, as District A =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(current_org() = :'A', 'A staff sign-in works in its own organization');
select t_ok(not exists (select 1 from people where id = :'BEA'), 'District A can''t see District B''s people');
select t_ok(not exists (select 1 from work_orders where id = :'wob'), 'District A can''t see District B''s work orders');
select t_ok(not exists (select 1 from work_order_sla where work_order = :'wob'), 'Views are filtered too');
select t_ok((select count(*) from org_units where id = 'maintenance') = 1
            and (select name from org_units where id = 'maintenance') <> 'Maintenance (District B)',
            'Both districts have a department called maintenance; each sees only its own');
select t_ok((select value #>> '{}' from settings where key = 'district_name') is distinct from 'Second ISD (synthetic)', 'Settings are per district');
select t_ok(not exists (select 1 from audit_log where detail = 'District B row'), 'District A can''t read District B''s audit log');
select t_ok((select count(*) from organizations) = 1 and (select id from organizations) = :'A', 'A district sees only its own organization');
select t_ok(not t_allowed(choose_organization(:'B')), 'You can''t switch into a district you don''t belong to');

-- The five tables with org_id that use their own policies instead of the wall (docs/organizations.md)
reset role;
insert into org_members (org_id, auth_user_id, role) values (:'B', :'BEA', 'owner') on conflict do nothing;
insert into user_org (auth_user_id, org_id) values (:'BEA', :'B') on conflict do nothing;
insert into org_stacks (org_id, stack_id) values (:'B', 'facilities') on conflict do nothing;
insert into demo_sessions (auth_user_id, persona, org_id) select :'BEA', key, :'B' from demo_personas limit 1;
set role authenticated;
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not exists (select 1 from org_members where org_id = :'B'), 'org_members: District A sees no one else''s membership');
select t_ok(not exists (select 1 from user_org where org_id = :'B'), 'user_org: you see only your own chosen district');
select t_ok(not exists (select 1 from org_stacks where org_id = :'B'), 'org_stacks: you see only your district''s stacks');
select t_ok(not exists (select 1 from demo_sessions where auth_user_id = :'BEA'), 'demo_sessions: you see only your own demo session');
select t_ok(not exists (select 1 from application_index where candidate <> auth.uid()), 'application_index: an applicant sees only their own applications');

-- Server functions run behind the same wall
select set_config('my.wob', :'wob', false);
select set_config('request.jwt.claim.sub', :'MIKE', false);
do $$ begin
  perform update_work_order(current_setting('my.wob', true), 'Completed', null, 'closing another district''s work');
exception when others then null;
end $$;
reset role;
select t_ok((select status from work_orders where id = :'wob') = 'Open', 'A district''s functions can''t change another district''s work order');

-- Even code that tries goes nowhere: k12_app, the role every server function runs as, is filtered by the wall
select set_config('request.jwt.claim.sub', :'ARCH', false);
set role k12_app;
update work_orders set status = 'Completed' where id = :'wob';
select t_ok((select count(*) from work_orders where id = :'wob') = 0, 'Server functions don''t even see the other district''s rows');
do $$ begin
  insert into settings (org_id, key, value, basis) values ('b0000000-0000-0000-0000-00000000000b', 'demo_mode', 'true', 'x');
  raise exception 'FAIL - wrote into another district';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Server functions can''t write into another district';
end $$;
reset role;
select t_ok((select status from work_orders where id = :'wob') = 'Open', 'District B''s work order is untouched');

-- ===== The wall, as District B =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(current_org() = :'B', 'District B''s staff work in District B');
reset role;
set role k12_app;
select t_ok(exists (select 1 from work_orders where id = :'wob') and (select count(*) from work_orders) = 1, 'District B''s server functions see only District B''s work orders');
reset role;
set role authenticated;
select t_ok((select name from org_units where id = 'maintenance') = 'Maintenance (District B)', 'District B sees its own maintenance department');
select t_ok(not exists (select 1 from people where id = :'ARCH'), 'District B can''t see District A''s people');

-- ===== Signed-out visitors =====
reset role;
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok(current_org() is null, 'A signed-out visitor is in no organization');
select t_ok((public_bond_dashboard('second')) ->> 'enabled' = 'false', 'A district''s bond dashboard is private until it publishes one');
reset role;

-- ===== Each district's audit chain stands on its own =====
select set_config('request.jwt.claim.sub', '', false);
select set_config('k12.org', :'A', false);
select write_audit('test.district_a', 'Allowed', 'District A row');
select t_ok((select ok and rows_checked >= 1 from verify_audit_chain()), 'District A''s audit chain verifies');
select set_config('k12.org', :'B', false);
select t_ok((select ok and rows_checked = 1 from verify_audit_chain()), 'District B''s audit chain verifies on its own');
select set_config('k12.org', '', false);

-- ===== The sweep visits every district =====
select t_ok((sweep_all_organizations()) ?& array['district', 'second'], 'The hourly sweep runs once per district');
set role authenticated;
select set_config('request.jwt.claim.sub', :'ARCH', false);
do $$ begin
  perform sweep_all_organizations();
  raise exception 'FAIL - a user ran the all-districts sweep';
exception when insufficient_privilege then
  raise notice 'ok - Only the server runs the all-districts sweep';
end $$;
reset role;

-- ===== Structure: nothing can quietly get around the wall =====
select t_ok(not (select rolbypassrls from pg_roles where rolname = 'k12_app'), 'k12_app does not bypass row-level security');
select t_ok(not exists (
  select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
     and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                           'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo', 'register_renter',
                           '_clone_org', 'reset_sandbox', 'my_organizations', '_enable_stacks',
                           -- starting a district and the practice district (0500; approved by the owner on Dec 23, 2026, docs/organizations.md)
                           '_build_organization', '_starting_district', '_stack_needs', 'start_practice', 'use_practice', '_signup_state',
                           -- the public job board (approved by the owner, Nov 2026; docs/organizations.md)
                           'public_jobs', 'public_job', 'public_districts', '_hire_orgs', 'my_applications',
                           'public_reference_form', 'public_submit_reference')),
  'Every server function runs behind the wall, except the reviewed cross-district few');
select t_ok(not exists (
  select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r'
     and c.relname not in ('organizations', 'org_members', 'user_org', 'org_stacks', 'stacks', 'import_kinds',
                           'demo_personas', 'demo_sessions', 'subscriptions', 'stack_catalog', 'chief_defaults',
                           'catalog_departments',
                           -- approved by the owner, Nov 2026 (docs/organizations.md): global catalogs with no district data
                           'capabilities', 'integration_connectors',
                           -- and the job board: a candidate's own profile, files and applications, readable only by them
                           'candidates', 'candidate_files', 'application_index',
                           -- the central legal baseline: state and federal law, schedules, setting definitions (approved by the owner, Nov 29, 2026)
                           'legal_baselines', 'legal_sources', 'legal_modules', 'legal_rules', 'legal_conflicts',
                           'legal_setting_defs', 'legal_setting_deps', 'parent_permission_categories',
                           'platform_safeguards', 'retention_schedules', 'retention_series',
                           -- Universal data is global (owner decision, 2026-11-30; CLAUDE.md, docs/organizations.md):
                           -- TEA's own account code lists, the same for every district and not a district's to
                           -- change. Read-only to staff; only migrations write them (BF-01, 0090). A district's
                           -- own accounts are records behind the wall; its edition is a settings row.
                           'fasrg_editions', 'fasrg_funds', 'fasrg_functions', 'fasrg_object_classes',
                           'fasrg_program_intents',
                           -- Code, not data: the functions stacks registered for Core to call (0144, decision 0003).
                           -- Written only by migrations through _register_provider; the same for every district.
                           'core_providers',
                           -- Universal data: what a state collection is (layout, code tables, rules), loaded only from
                           -- the agency's published standards by migration (0145). A district's runs are behind the wall.
                           'report_collections', 'report_collection_feeds', 'report_record_types', 'report_code_tables',
                           'report_rules',
                           -- Code: the notification topics stacks raise (0146). A district's wording is behind the wall.
                           'notification_topics',
                           -- Universal data: the IRS withholding and FICA tables and the TRS rates, the same for every
                           -- district, loaded only by migration from the official publishers, with their sources (0149, 0257).
                           'tax_tables', 'trs_rates', 'payroll_rate_sources', 'payroll_order_limits',
                           -- Universal data: what an invoice, a receipt or a packing slip looks like (0310), and what
                           -- state and federal law ask of a contract, each with its official page and the day it was
                           -- read (0311). The same for every district, written only by migrations. A district's own
                           -- contract rules, reviews and answers are behind the wall.
                           'document_kinds', 'contract_rules',
                           -- Code: which domains the sync engine can sync and which provider imports each (0150).
                           'sync_domains',
                           -- Universal data: what the State publishes for educator appraisal (the names of each
                           -- framework's domains, dimensions and indicators, and where each rule comes from and whether
                           -- it is in effect), the same for every district, loaded only by migration (0186). A
                           -- district's adopted copy, its governance record and its appraisals are behind the wall.
                           'elv_sources', 'elv_library',
                           -- Universal data: what Educ. Code 11.252(a) and 11.253(d) say an improvement plan provides for,
                           -- and the sources they were read from with the day each was read (0214). The same for every
                           -- district, written only by migrations. A district's plans and what it points at them are
                           -- behind the wall.
                           -- fp_library (0221) is the same case: an agency's published compliance items, each with its
                           -- source, standing and version. A district's grants, requirements and files are behind the wall.
                           'pf_sources', 'pf_requirements', 'fp_library',
                           -- Universal data: what Texas law, agency rules and agency guidance ask of a district that
                           -- carries students, and what three map providers' terms allow, each with its source and the
                           -- day it was read (0237). Written only by migrations. A district's riders, routes, drivers
                           -- and buses are behind the wall.
                           'tr_sources', 'tr_requirements',
                           -- Universal data: what federal law and the Texas agency ask of a district for asbestos and
                           -- pest control, each with its official page and the day it was read (0361). Written only by
                           -- migrations. A district's places, checks, people and treatments are behind the wall.
                           'building_rules',
                           -- Universal data: each law K12 Stack rests on with its official page and the day it was read, the
                           -- questions every district's own counsel answers, and what each answer opens (0880). Written only
                           -- by migrations. A district's answers (counsel_answers) are behind the wall.
                           'law_sources', 'counsel_gates', 'counsel_questions',
                           -- Code: the series each kind of transportation record is classified under (0248).
                           'tr_retention_map',
                           -- Universal data: what Texas law, the commissioner's rules and agency guidance ask of a
                           -- district for school safety, each with its source and the day and way it was read, and
                           -- what the State's schedule names for these records (0260). Written only by migrations.
                           'ss_sources', 'ss_requirements', 'ss_retention',
                           -- Universal data: the five paired terms 19 TAC 150.1002(g) gives for rating the performance
                           -- of a teacher's students (0192), written only by migrations.
                           'elv_sp_terms',
                           -- Code: which SD3575-05 subseries each kind of Elevate record is classified under (0198),
                           -- written only by migrations. A district's classifications are behind the wall.
                           'elv_retention_map',
                           -- Code: the class of every student field, the export kinds and the named shares to other
                           -- stacks (0152), written only by migrations. A district's switches, exports and logs are
                           -- behind the wall. The two defaults tables are suggested starting values, copied per district.
                           'sis_fields', 'sis_export_kinds', 'sis_shares', 'sis_role_defaults', 'sis_setting_defaults',
                           -- Universal data: kinds of building equipment and what a point on one measures (0165), named
                           -- after Project Haystack's tags, written only by migrations. A district's equipment is behind the wall.
                           'energy_equipment_types', 'energy_point_roles',
                           -- Universal data: what state law requires of a school board (0167), each rule with its source
                           -- and the date it was read, written only by migrations. A district's obligations are behind the wall.
                           'governance_requirements',
                           -- Universal data: where law, rules and guidance for a Texas district are published (0172), the
                           -- same for every district, written only by migrations. A district's recorded changes are behind the wall.
                           'governance_sources',
                           -- Universal data: the holidays Government Code section 662.003 names (0175), written only by
                           -- migrations. The chapter 552 rules themselves are legal_rules rows (baseline TX-2026.12.0, 0176),
                           -- read through the pir_rules view. A district's own nonbusiness days and its counsel's readings
                           -- are behind the wall.
                           'pir_holidays',
                           -- Code: the steps a person can record on a request and the rule each belongs to (0175).
                           'pir_clock_kinds',
                           -- Code: the connectors the software knows, what each can search and what it asks of the
                           -- outside system (0178). A district's own connection, its health and its searches are
                           -- behind the wall.
                           'pir_connector_kinds',
                           -- Code: the kinds of material review sends to a person with particular care, and the
                           -- starter words that raise each flag (0179). Not law and not exceptions. A district's
                           -- suggestions and decisions are behind the wall.
                           'pir_review_categories', 'pir_review_cues',
                           -- Code: the website screens the phone has natively and who sees each (0272), written only by
                           -- migrations. What a person may open is decided by each screen's own check.
                           'app_screens',
                           -- Code: each stack's settings categories, import kinds and who sees its shared screens (0278),
                           -- copied from stacks/manifest.js and app/menu-rules.js and written only by migrations.
                           'app_stack_settings', 'app_stack_imports', 'app_shared_screens', 'app_menu_screens',
                           -- Whether a new district may start here, and who the owner invited (0500): asked before a district exists.
                           'signup_doors', 'signup_invites',
                           -- Code: the fingerprints of our own made-up files (0548), written only by migrations. No row is a district's.
                           'made_up_files',
                           -- Code: what each stack needs to start, the words other programs use for our columns, our made-up rows
                           -- (0540 to 0542, from stacks/start.js), and the lists that can leave the app (0543). The same for every
                           -- district, written only by migrations. A district's progress, matches and exports are behind the wall.
                           'setup_stacks', 'setup_items', 'setup_choices', 'setup_screens', 'setup_edges', 'setup_counts', 'setup_aliases', 'setup_samples', 'feeds',
                           -- Code: the starter goals of each stack and the measures that serve them (0380 to 0383), the same for
                           -- every district, written only by migrations. A district's own goals and targets are behind the wall.
                           'goal_library', 'measure_library',
                           -- The law's own figure: the amount from which a payment is reported on a 1099, by year (0607), the
                           -- same for every district and written only by migrations.
                           'information_return_limits',
                           -- Law: the State's published minimum salaries (0571), the same for every district, written only by migrations.
                           'state_minimum_salaries',
                           -- The law's own figures, by year, written only by migrations: how much of a person's wages the State taxes
                           -- (0615), and the most a health plan may cost an employee (0618).
                           'state_wage_bases', 'affordable_shares')
     and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname
                       and p.policyname = 'org_wall' and p.permissive = 'RESTRICTIVE')),
  'Every district table has the organization wall');
-- Sandboxes copy tables parents first (0082); a cycle between tables would need deferrable keys
select t_ok(not exists (select 1 from _clone_cycles(array['organizations', 'org_members', 'user_org', 'org_stacks', 'import_batches', 'renter_accounts',
    'wo_drafts', 'demo_sessions']) where not is_deferrable),
  'Every table a sandbox copies comes after the tables it points to, or the key between them is deferrable');
select t_ok(not exists (
  select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'v' and not coalesce('security_invoker=true' = any (c.reloptions), false)),
  'Every view runs as the person reading it, so the wall applies');
-- Function grants (0083; drift report section 3.1). The stub copies Supabase's default function privileges, so these see what production sees.
select t_ok(exists (select 1 from pg_default_acl a where a.defaclobjtype = 'f' and a.defaclnamespace = 'public'::regnamespace
                     and array_to_string(a.defaclacl, ',') ~ 'authenticated=X'),
  'The test stub grants new functions to authenticated, as Supabase does');
select t_ok(not exists (
  select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and _internal_function(p.oid)
     and (has_function_privilege('authenticated', p.oid, 'execute') or has_function_privilege('anon', p.oid, 'execute'))),
  'No browser can run an internal function: event handlers, sweeps, triggers, authority calculators or unshared helpers');
select t_ok(not exists (
  select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
     and has_function_privilege('anon', p.oid, 'execute') and p.proname <> 'current_org' and p.proname not like 'public\_%'
     and p.proname not in ('t_ok', 't_allowed', 't_rec')),  -- the test helpers, loaded after the migrations
  'Without a session, only current_org and the public_ portal functions can be run');
select t_ok((select count(*) from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname like 'public\_%'
               and not has_function_privilege('anon', p.oid, 'execute')) = 0,
  'Every public_ portal function stays open to visitors without a session');
select t_ok(not exists (
  select 1 from unnest(array['sub_sweep_all', 'sub_sweep', 'hiring_sweep', 'finance_on_po_released', 'finance_on_goods_received',
                             'procurement_on_part_issued', 'match_invoice', 'approval_limit', 'board_threshold', 'setting_num',
                             '_hand_functions_to_app', '_org_table', 'audit_row_hash']) f
    join pg_proc p on p.proname = f and p.pronamespace = 'public'::regnamespace
   where has_function_privilege('authenticated', p.oid, 'execute')),
  'The functions the drift report found open are closed');
do $$ begin
  set local role authenticated;
  begin
    perform sub_sweep_all();
    raise exception 'sub_sweep_all ran for a signed-in user';
  exception when insufficient_privilege then null;
  end;
  reset role;
end $$;
select t_ok(true, 'A signed-in user calling sub_sweep_all (every district) is refused');
-- A function a row-level policy calls must be executable by signed-in users, or every read of that table fails (0088)
select t_ok(not exists (select 1 from pg_proc p
     join pg_depend d on d.refclassid = 'pg_proc'::regclass and d.refobjid = p.oid and d.classid = 'pg_policy'::regclass
    where p.pronamespace = 'public'::regnamespace and not has_function_privilege('authenticated', p.oid, 'execute')),
  'Signed-in users can run every function a row-level policy calls');

-- Every function pins its search_path (0084; Supabase advisor function_search_path_mutable)
select t_ok(not exists (
  select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
     and p.proname not in ('t_ok', 't_allowed', 't_rec')  -- the test helpers, loaded after the migrations
     and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')),
  'Every function in public pins its search_path');
-- Cybersecurity coordinator: level 3 and up only (owner decision, 2026-11-29; 0087)
select t_ok((select prosrc from pg_proc where proname = 'cyber_people_options' and pronamespace = 'public'::regnamespace) ~ 'level >= 3',
  'Only people at level 3 and up can be picked as the cybersecurity coordinator');
