-- Elevate Stack, phase 12 (0198): the walls, checked across the whole stack. Every district table is behind the
-- organization wall and closed to direct reads; every write and read is a server function; the State's data is the only
-- thing outside the wall; nothing outside Elevate reads its tables; Elevate reads no student table; what Elevate tells
-- other stacks never carries a rating; a legal hold guards every table of district records.
-- Run: core/tests/run.sh stacks/elevate/tests/security.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set B 'b0000000-0000-0000-0000-0000000000e1'

create temp table elv_global (t text);
insert into elv_global values ('elv_sources'), ('elv_library'), ('elv_sp_terms'), ('elv_retention_map');

select t_ok(not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
                         where c.relkind = 'r' and c.relname like 'elv\_%' and c.relname not in (select t from elv_global)
                           and not exists (select 1 from pg_policies p where p.tablename = c.relname and p.policyname = 'org_wall' and p.permissive = 'RESTRICTIVE')),
            'Every Elevate table that holds district data is behind the organization wall');
select t_ok(not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
                         where c.relkind = 'r' and c.relname like 'elv\_%' and c.relname not in (select t from elv_global) and has_table_privilege('authenticated', c.oid, 'select')),
            'A signed-in browser reads no Elevate table directly; screens read server functions');
select t_ok(not exists (select 1 from pg_class c where c.relname in (select t from elv_global) and (has_table_privilege('authenticated', c.oid, 'insert') or has_table_privilege('authenticated', c.oid, 'update') or has_table_privilege('k12_app', c.oid, 'update'))),
            'The State''s data and the code tables outside the wall are written only by migrations');
select t_ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
                         where p.proname like 'elevate\_%' and p.proname <> 'elevate_digest_all' and (not p.prosecdef or pg_get_userbyid(p.proowner) <> 'k12_app' or not exists (select 1 from unnest(p.proconfig) x where x like 'search_path=%'))),
            'Every Elevate server function runs as k12_app, which cannot pass the wall, with its search path fixed');
-- The one that lists the districts runs as the timer (0816): k12_app sees none. It picks a district and calls _elv_digest, which is k12_app's.
select t_ok((select not p.prosecdef and exists (select 1 from unnest(p.proconfig) x where x like 'search_path=%') and not has_function_privilege('authenticated', p.oid, 'execute') and not has_function_privilege('anon', p.oid, 'execute')
               from pg_proc p where p.oid = 'elevate_digest_all()'::regprocedure)
            and (select p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app' from pg_proc p where p.oid = '_elv_digest()'::regprocedure),
            'The weekly timer alone runs as the timer, nobody signed in can call it, and its work in each district is k12_app''s');
select t_ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public' where (p.proname like 'elevate\_%' or p.proname like '\_elv\_%') and has_function_privilege('anon', p.oid, 'execute')),
            'Nothing in Elevate is callable without signing in');
select t_ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public' where p.proname like '\_elv\_%' and p.prosecdef and has_function_privilege('authenticated', p.oid, 'execute')),
            'Elevate''s helpers are not callable from a browser');
select t_ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
                         where p.proname !~ '^(elevate_|_elv_|pg_temp)' and p.prosrc ~ '\melv_[a-z_]+\M' and p.proname not in ('_hand_functions_to_app')),
            'Nothing outside Elevate reads its tables: other stacks hear only its events (the Employee Stack and Human Resource included)');
select t_ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
                         where (p.proname like 'elevate\_%' or p.proname like '\_elv\_%') and p.prosrc ~* '(from|join)\s+(students|student_[a-z_]+|sis_[a-z_]+|class_enrollments|grades|submissions|standards|curriculum_items)\M'),
            'Elevate reads no student table and none of Teaching and Learning''s: no student is named or stored in Elevate');
select t_ok((select count(*) from unnest(array['elv_frameworks', 'elv_evaluations', 'elv_events', 'elv_observations', 'elv_feedback', 'elv_evidence', 'elv_evidence_tags', 'elv_responses', 'elv_goals',
               'elv_conferences', 'elv_ratings', 'elv_coaches', 'elv_plans', 'elv_plan_items', 'elv_learning', 'elv_orientations', 'elv_consents', 'elv_second_appraisals', 'elv_rating_history',
               'elv_growth_measures', 'elv_growth_results', 'elv_goal_ratings', 'elv_self_assessments', 'elv_releases', 'elv_tia_records', 'elv_suggestions']) t
              where exists (select 1 from pg_trigger g where g.tgrelid = t::regclass and pg_get_triggerdef(g.oid) like '%_legal_hold_guard%')) = 26,
            'A legal hold blocks deleting any of the 26 tables that hold district appraisal records');
select t_ok(not exists (select 1 from pg_proc p where p.proname like 'elevate\_%' and p.prosrc ~ '_publish\(''elevate\.[a-z_.]+'', jsonb_build_object\([^;]*''(level|level_rank|rank|rating|rationale|score)''[^;]*\)'),
            'No event Elevate raises carries a level, a rating or its reason');
select t_ok(not exists (select 1 from information_schema.columns where table_name like 'elv\_%' and column_name ~ '(score|total|overall|average|composite)'),
            'No Elevate table or view holds a score, a total or an overall rating');

-- ===== two districts =====
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-elevate');
select set_config('k12.org', :'B', false);
insert into people (id, full_name, title, level, email) values ('b0000000-0000-0000-0000-0000000000e2', 'Bea Other', 'Teacher', 1, 'bea@second.example'),
  ('b0000000-0000-0000-0000-0000000000e3', 'Bo Other', 'Principal', 3, 'bo@second.example');
insert into elv_cycles (id, name, starts, ends) values ('b0000000-0000-0000-0000-0000000000e4', 'Their year', current_date - 100, current_date + 200);
insert into elv_frameworks (id, name, short, kind, origin, version, status) values ('b0000000-0000-0000-0000-0000000000e5', 'Their framework', 'THEIRS', 'Teacher', 'Local', '1', 'Draft');
insert into elv_evaluations (id, cycle, employee, appraiser, framework) values ('b0000000-0000-0000-0000-0000000000e6', 'b0000000-0000-0000-0000-0000000000e4',
  'b0000000-0000-0000-0000-0000000000e2', 'b0000000-0000-0000-0000-0000000000e3', 'b0000000-0000-0000-0000-0000000000e5');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role k12_app;
select t_ok((select count(*) from elv_evaluations where id = 'b0000000-0000-0000-0000-0000000000e6') = 0 and (select count(*) from elv_frameworks where short = 'THEIRS') = 0,
            'Inside one district, even the server functions'' own role sees nothing of another district''s appraisals');
reset role;
