-- Need-to-know reads (0217, work order 2026-12-10 tasks 1 and 2).
-- Runs on the demo district: each demo person asks the database directly, as a browser could, and reads only what
-- their job needs. The first half is structural and fails the release if a table is opened to "any staff" again.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql

-- 1. No table is readable by level alone, except the nine listed in 0217 and org_sign_in (0223), with the reason for each.
-- A level-only rule has three spellings once Postgres stores it: "(SELECT current_level())", the
-- "(SELECT coalesce(current_level(), 0))" form 0123 to 0133 used, and a bare "current_level()". 0217's guard knew only
-- the first, which is how sixteen finance and purchasing tables stayed open (0223). This one knows all three.
create or replace function ntk_level_term() returns text language sql immutable as $$
  select $t$(SELECT current_level\(\) AS current_level\)|SELECT COALESCE\(current_level\(\), 0\) AS "coalesce"\)|current_level\(\))$t$
$$;
select t_ok(
  not exists (
    select 1 from pg_policies
     where schemaname = 'public' and permissive = 'PERMISSIVE' and cmd in ('SELECT', 'ALL') and roles::text like '%authenticated%'
       and qual ~ ('^[\s(]*' || ntk_level_term() || '\s*>= 1\)(\s*AND [\s(]*' || ntk_level_term() || '\s*<= [56]\))?[\s)]*$')
       and tablename not in ('calendar_workdays', 'work_calendars', 'leave_types', 'pay_dates', 'credential_types', 'import_kinds',
                             'notification_templates', 'role_capabilities', 'people', 'org_sign_in')),
  'No table is readable by every employee except the nine 0217 lists and org_sign_in: '
  || coalesce((select string_agg(tablename, ', ') from pg_policies
                where schemaname = 'public' and permissive = 'PERMISSIVE' and cmd in ('SELECT', 'ALL') and roles::text like '%authenticated%'
                  and qual ~ ('^[\s(]*' || ntk_level_term() || '\s*>= 1\)(\s*AND [\s(]*' || ntk_level_term() || '\s*<= [56]\))?[\s)]*$')
                  and tablename not in ('calendar_workdays', 'work_calendars', 'leave_types', 'pay_dates', 'credential_types', 'import_kinds',
                                        'notification_templates', 'role_capabilities', 'people', 'org_sign_in')), 'none'));

select t_ok(
  (select bool_and(q ~ ('^[\s(]*' || ntk_level_term() || '\s*>= 1\)(\s*AND [\s(]*' || ntk_level_term() || '\s*<= [56]\))?[\s)]*$'))
     from unnest(array['((( SELECT current_level() AS current_level) >= 1) AND (( SELECT current_level() AS current_level) <= 5))',
                       '((( SELECT COALESCE(current_level(), 0) AS "coalesce") >= 1) AND (( SELECT COALESCE(current_level(), 0) AS "coalesce") <= 5))',
                       '((current_level() >= 1) AND (current_level() <= 6))', '(( SELECT current_level() AS current_level) >= 1)']) q)
  and not ('((( SELECT current_level() AS current_level) >= 1) AND app_staff(''business_office''::text))'
           ~ ('^[\s(]*' || ntk_level_term() || '\s*>= 1\)(\s*AND [\s(]*' || ntk_level_term() || '\s*<= [56]\))?[\s)]*$')),
  'The guard knows every spelling of a level-only rule, and leaves a need-to-know rule alone');

-- 2. Each demo person, signed in, counts what they can read.
create temp table ntk (persona text, rel text, n int);
grant all on ntk to authenticated;
insert into auth.users (id, is_anonymous) select md5('ntk' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ntk' || key)::uuid, key from demo_personas where person is not null;
create temp table ntk_totals as
  select 'invoices' rel, (select count(*) from invoices)::int n union all select 'purchase_orders', (select count(*) from purchase_orders)
  union all select 'requisitions', (select count(*) from requisitions) union all select 'work_orders', (select count(*) from work_orders)
  union all select 'it_tickets', (select count(*) from it_tickets) union all select 'change_orders', (select count(*) from change_orders)
  union all select 'pay_apps', (select count(*) from pay_apps) union all select 'budget_lines', (select count(*) from budget_lines)
  union all select 'positions', (select count(*) from positions) union all select 'role_assignments', (select count(*) from role_assignments)
  union all select 'reservations', (select count(*) from reservations) union all select 'events', (select count(*) from events)
  union all select 'legal_holds', (select count(*) from legal_holds) union all select 'vendor_profiles', (select count(*) from vendor_profiles)
  union all select 'records:vendor', (select count(*) from records where kind = 'vendor') union all select 'records:bank_account', (select count(*) from records where kind = 'bank_account')
  union all select 'records:device', (select count(*) from records where kind = 'device') union all select 'records:location', (select count(*) from records where kind = 'location')
  union all select 'people', (select count(*) from people) union all select 'person_capabilities', (select count(*) from person_capabilities)
  union all select 'budget_versions', (select count(*) from budget_versions) union all select 'coding_rules', (select count(*) from coding_rules);
grant select on ntk_totals to authenticated;

set role authenticated;
do $$
declare p record; r record; c int;
begin
  for p in select key from demo_personas where person is not null
            and key in ('campus_teacher', 'campus_custodian', 'campus_sub', 'bo_ap_clerk', 'bo_finance_chief', 'pur_buyer', 'pur_requester', 'wo_director',
                        'wo_tech', 'fr_coordinator', 'pm_manager', 'hr_clerk', 'it_helpdesk', 'it_director', 'core') loop
    perform set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || p.key)::uuid, 'is_anonymous', true)::text, false);
    for r in select rel from ntk_totals loop
      if r.rel like 'records:%' then execute format('select count(*) from records where kind = %L', split_part(r.rel, ':', 2)) into c;
      else execute format('select count(*) from %I', r.rel) into c; end if;
      insert into ntk values (p.key, r.rel, c);
    end loop;
  end loop;
end $$;
reset role;

create or replace function ntk_n(p_persona text, p_rel text) returns int language sql as $$ select n from ntk where persona = p_persona and rel = p_rel $$;
create or replace function ntk_all(p_persona text, p_rels text[]) returns boolean language sql as $$
  select bool_and(k.n = t.n and t.n > 0) from unnest(p_rels) x(rel) join ntk k on k.persona = p_persona and k.rel = x.rel join ntk_totals t on t.rel = x.rel $$;
create or replace function ntk_none(p_persona text, p_rels text[]) returns boolean language sql as $$
  select bool_and(k.n = 0) from unnest(p_rels) x(rel) join ntk k on k.persona = p_persona and k.rel = x.rel $$;

-- A teacher, a custodian and a substitute: the directory and places, nothing of the district's business
select t_ok(ntk_none('campus_teacher', array['invoices', 'purchase_orders', 'change_orders', 'pay_apps', 'budget_lines', 'positions', 'reservations', 'legal_holds',
                                             'vendor_profiles', 'records:vendor', 'records:bank_account', 'records:device', 'person_capabilities']),
            'A teacher reads no invoices, orders, construction records, budgets, positions, bookings, legal holds, vendors, bank accounts or devices');
select t_ok(ntk_none('campus_custodian', array['invoices', 'purchase_orders', 'requisitions', 'change_orders', 'budget_lines', 'positions', 'legal_holds', 'records:bank_account']),
            'A custodian reads none of them either');
select t_ok(ntk_none('campus_sub', array['invoices', 'purchase_orders', 'requisitions', 'work_orders', 'it_tickets', 'positions', 'legal_holds', 'records:vendor']),
            'Nor does a substitute');
select t_ok(ntk_n('campus_teacher', 'work_orders') < (select n from ntk_totals where rel = 'work_orders')
        and ntk_n('campus_teacher', 'it_tickets') < (select n from ntk_totals where rel = 'it_tickets')
        and ntk_n('campus_teacher', 'events') < (select n from ntk_totals where rel = 'events'),
            'A teacher reads only the work orders, tech tickets and events that are their own');
select t_ok(ntk_n('campus_teacher', 'role_assignments') = (select count(*) from role_assignments ra where ra.department_id in
              (select mine.department_id from role_assignments mine join demo_personas d on d.person = mine.person_id where d.key = 'campus_teacher'))
        and ntk_n('campus_teacher', 'role_assignments') < (select n from ntk_totals where rel = 'role_assignments'),
            'A teacher reads the role assignments at their own campus and no other');
select t_ok(ntk_all('campus_teacher', array['people', 'records:location']), 'A teacher still reads the staff directory and the list of places');

-- Each office reads its own work, whole
select t_ok(ntk_all('bo_ap_clerk', array['invoices', 'purchase_orders', 'requisitions', 'budget_lines', 'vendor_profiles', 'records:vendor', 'records:bank_account']),
            'Accounts Payable reads invoices, orders, requisitions, budget lines, vendors and bank accounts');
select t_ok(ntk_all('pur_buyer', array['purchase_orders', 'requisitions', 'vendor_profiles', 'records:vendor']), 'Purchasing reads orders, requisitions and vendors');
select t_ok(ntk_all('wo_director', array['work_orders']) and ntk_all('wo_tech', array['work_orders']), 'Maintenance reads every work order');
select t_ok(ntk_all('it_helpdesk', array['it_tickets', 'records:device']) and ntk_all('it_director', array['it_tickets']), 'Technology reads every tech ticket and device');
select t_ok(ntk_all('pm_manager', array['change_orders', 'pay_apps', 'invoices']), 'Construction reads change orders, pay applications and invoices');
select t_ok(ntk_all('fr_coordinator', array['reservations']), 'Facility Rentals reads every booking');
select t_ok(ntk_all('hr_clerk', array['positions', 'role_assignments']), 'Human Resources reads positions and role assignments');
select t_ok(ntk_all('bo_finance_chief', array['invoices', 'purchase_orders', 'budget_lines', 'records:bank_account']), 'The chief over finance reads its records');

-- And not each other's
select t_ok(ntk_none('wo_tech', array['invoices', 'budget_lines', 'change_orders', 'pay_apps', 'reservations', 'legal_holds', 'records:bank_account', 'records:device']),
            'A maintenance technician reads no invoices, budgets, construction records, bookings, legal holds, bank accounts or devices');
select t_ok(ntk_none('it_helpdesk', array['invoices', 'budget_lines', 'change_orders', 'reservations', 'legal_holds', 'records:bank_account']),
            'The help desk reads no invoices, budgets, construction records, bookings, legal holds or bank accounts');
select t_ok(ntk_none('fr_coordinator', array['invoices', 'budget_lines', 'change_orders', 'it_tickets', 'positions', 'records:bank_account']),
            'Facility Rentals reads no invoices, budgets, construction records, tech tickets, positions or bank accounts');
select t_ok(ntk_none('hr_clerk', array['invoices', 'budget_lines', 'change_orders', 'reservations', 'records:bank_account']),
            'Human Resources reads no invoices, budgets, construction records, bookings or bank accounts');
select t_ok(ntk_n('pur_requester', 'requisitions') > 0 and ntk_none('pur_requester', array['invoices', 'budget_lines', 'records:bank_account']),
            'A campus requester reads their department''s requisitions and no invoices, budgets or bank accounts');

-- The System Architect sets up structure and reads no records
-- 0223: the finance and purchasing tables the old guard missed.
select t_ok((select n from ntk_totals where rel = 'budget_versions') > 0 and (select n from ntk_totals where rel = 'coding_rules') > 0,
  'The demo has budget versions and coding rules to test with');
select t_ok(ntk_none('campus_teacher', array['budget_versions', 'coding_rules']) and ntk_none('campus_custodian', array['budget_versions', 'coding_rules']),
  'A teacher and a custodian read no budget versions or coding rules (0223)');
select t_ok(ntk_none('wo_tech', array['budget_versions']) and ntk_none('it_helpdesk', array['budget_versions']), 'Budget versions stay with Business and Finance (0223)');
select t_ok(ntk_all('bo_finance_chief', array['budget_versions', 'coding_rules']) and ntk_all('bo_ap_clerk', array['budget_versions']),
  'Business and Finance still reads budget versions and coding rules (0223)');
select t_ok(ntk_all('pur_requester', array['coding_rules']), 'A department requester still reads the coding rules the new requisition form offers (0223)');

select t_ok(ntk_all('core', array['role_assignments', 'people'])
        and ntk_none('core', array['invoices', 'purchase_orders', 'requisitions', 'work_orders', 'it_tickets', 'change_orders', 'budget_lines', 'reservations']),
            'The System Architect reads the structure and none of the operational records');

-- The employee ID is not part of the staff directory (0218)
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'campus_teacher')::uuid, 'is_anonymous', true)::text, false);
do $$ begin
  perform employee_id from people limit 1;
  raise exception 'FAIL - A teacher read employee IDs from the staff directory';
exception when insufficient_privilege then null; end $$;
select count(*) as teacher_ids, count(*) filter (where person = current_person_id()) as teacher_own from employee_ids() \gset
select employee_id_of((select person from demo_personas where key = 'hr_director')) is null as teacher_other \gset
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'hr_clerk')::uuid, 'is_anonymous', true)::text, false);
select count(*) as hr_ids from employee_ids() \gset
select count(*) as hr_roster_ids from hr_roster where employee_id is not null \gset
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'wo_director')::uuid, 'is_anonymous', true)::text, false);
select count(*) filter (where person <> current_person_id()) as wo_ids from employee_ids() \gset
reset role;
select t_ok(true, 'The staff directory refuses the employee ID column');
select t_ok(:teacher_ids = :teacher_own and :teacher_ids <= 1 and :'teacher_other'::boolean, 'A teacher is given their own employee ID and nobody else''s');
select t_ok(:hr_ids = (select count(*) from people where employee_id is not null) and :hr_ids > 1 and :hr_roster_ids > 0, 'Human Resources is given every employee ID, and its roster still shows them');
select t_ok(:wo_ids = 0, 'A maintenance director is given no one else''s employee ID');
select t_ok(not exists (select 1 from pg_class c where c.relkind = 'v' and c.relnamespace = 'public'::regnamespace and pg_get_viewdef(c.oid) ~ '\mp\.employee_id\M'),
            'No view selects the employee ID column directly');

-- Finance views ask who is reading (0224). Fourteen functions that the receipts, bank reconciliation, month-end and
-- grant screens call ran with the owner's rights and asked nobody's role, so any signed-in person read undeposited
-- receipts (payer and amount), bank matching and the month's totals through them while the tables refused the same
-- person. Each now asks before it answers; a function replaced later without the question fails here.
select t_ok(not exists (
  select 1 from pg_proc where pronamespace = 'public'::regnamespace
     and proname in ('undeposited_receipts', 'stranded_deposits', 'clearing_receipts', 'deposit_state', 'reconciliation_state', 'outstanding_checks',
                     'deposits_in_transit', 'bank_line_candidates', 'cash_not_in_a_bank_account', 'period_checklist', 'period_blockers',
                     'grant_budget_to_actual', 'bank_accounts_unreconciled', 'recurring_not_posted')
     and prosrc !~ '(finance_staff|app_staff)\('),
  'Every finance view asks who is reading before it answers: '
  || coalesce((select string_agg(proname, ', ') from pg_proc where pronamespace = 'public'::regnamespace
       and proname in ('undeposited_receipts', 'stranded_deposits', 'clearing_receipts', 'deposit_state', 'reconciliation_state', 'outstanding_checks',
                       'deposits_in_transit', 'bank_line_candidates', 'cash_not_in_a_bank_account', 'period_checklist', 'period_blockers',
                       'grant_budget_to_actual', 'bank_accounts_unreconciled', 'recurring_not_posted')
       and prosrc !~ '(finance_staff|app_staff)\('), 'none'));
select t_ok(not exists (
  select 1 from pg_proc where pronamespace = 'public'::regnamespace and proname ~ '^_.*_(rows|all)$'
     and proname ~ '^_(undeposited|stranded|clearing|deposit|reconciliation|outstanding|deposits|bank_|cash_not|period_|grant_budget|recurring)'
     and has_function_privilege('authenticated', oid, 'execute')),
  'The unchecked bodies of the finance views are not callable by a signed-in user');
-- What is there to see, read as the owner from the bodies themselves (the owner is nobody's finance staff)
select count(*) as fin_undeposited from _undeposited_receipts_rows() \gset
select (_period_checklist_all(current_date) ->> 'ledger_entries')::int as fin_ledger, (_period_checklist_all(current_date) ->> 'expense_total')::numeric as fin_expense \gset
select id as fin_deposit from deposits order by id limit 1 \gset
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'wo_tech')::uuid, 'is_anonymous', true)::text, false);
select count(*) as tech_undeposited from undeposited_receipts() \gset
select coalesce(period_checklist(current_date) ->> 'ledger_entries', 'none') as tech_ledger, coalesce(period_checklist(current_date) ->> 'expense_total', 'none') as tech_expense \gset
select count(*) as tech_blockers from period_blockers(date_trunc('month', current_date)::date) \gset
select coalesce(reconciliation_state('none') ->> 'error', '') as tech_recon \gset
select coalesce(match_bank_lines('none') ->> 'allowed', 'ran') as tech_match \gset
select coalesce(deposit_state(:'fin_deposit') ->> 'total', 'none') as tech_deposit \gset
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'campus_teacher')::uuid, 'is_anonymous', true)::text, false);
select count(*) as teacher_undeposited from undeposited_receipts() \gset
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'nobody')::uuid, 'is_anonymous', true)::text, false);
select count(*) as anon_undeposited from undeposited_receipts() \gset
select set_config('request.jwt.claims', json_build_object('sub', md5('ntk' || 'bo_ap_clerk')::uuid, 'is_anonymous', true)::text, false);
select count(*) as ap_undeposited from undeposited_receipts() \gset
select (period_checklist(current_date) ->> 'ledger_entries')::int as ap_ledger, (period_checklist(current_date) ->> 'expense_total')::numeric as ap_expense \gset
select (deposit_state(:'fin_deposit') ->> 'count')::int as ap_deposit \gset
select count(*) as ap_blockers from period_blockers(date_trunc('month', current_date)::date) \gset
reset role;
select t_ok(:fin_undeposited > 0 and :fin_ledger > 0, 'The demo district has undeposited receipts and ledger entries this month');
select t_ok(:tech_undeposited = 0 and :teacher_undeposited = 0 and :anon_undeposited = 0,
  'A technician, a teacher and a sign-in with no person are given no undeposited receipts');
select t_ok(:'tech_ledger' = 'none' and :'tech_expense' = 'none' and :'tech_deposit' = 'none' and :tech_blockers = 0
        and :'tech_recon' like '%business office%',
  'A technician is given no ledger totals in the month-end checklist, no month-end blockers, no deposit and no reconciliation');
select t_ok(:'tech_match' = 'false', 'A technician cannot set the bank-line matcher running');
select t_ok((select count(*) from bank_lines where match_kind = 'Automatic') > 0,
  'The demo statement still matched itself when it was loaded, with nobody signed in');
select t_ok(:ap_undeposited = :fin_undeposited and :ap_ledger = :fin_ledger and :ap_expense = :fin_expense and :ap_deposit >= 0 and :ap_blockers >= 0,
  'Accounts Payable is still given all of them');
