-- The Project Management Stack's screens on the phone (migration 0284), on the demo district: who is given each screen,
-- as the website's menu gives it; each reader answers only what the same person reads on the website; a pay
-- application's row opens the Face ID card the phone already has (0249, 0273) for whoever may take its step; the forms
-- run the stack's own functions; and Funding stays read only, with recording a bond sale on the website.
-- Run from the repo root, on a database with 0284 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/projects_screens_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('pj' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('pj' || key)::uuid, key from demo_personas where person is not null;
create function pj_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('pj' || p_persona)::uuid::text, false) $$;
-- The person's Projects screens, without the ones the server describes (their own tests hold those).
create function pj_described() returns text[] language sql security definer as $$ select array_agg(split_part(label, '/', 2)) from core_providers where kind = 'screen' and label like 'projects/%' $$;
grant execute on function pj_described() to authenticated;
create function pj_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'projects' and s ->> 'screen' not in ('Settings', 'Import', 'Signatures') and not s ->> 'screen' = any (pj_described()) $$;
create function pj_n(p jsonb, p_key text) returns int language sql as $$ select jsonb_array_length(coalesce(p -> p_key, '[]')) $$;
grant execute on function pj_as(text), pj_screens(), pj_n(jsonb, text) to authenticated;

select (select c.id from construction_contracts c where c.kind = 'Professional services' and c.project = 'CP-DEMO2' limit 1) as ae \gset

select t_ok((select count(*) from app_screens where stack = 'projects' and may = '_app_menu_may(text,text)'::regprocedure and screen in ('Overview', 'Projects', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report', 'Funding')) = 7,
            'Seven Projects screens are registered, each following the website''s menu');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'projects' and sort < 900 and screen not in (select split_part(label, '/', 2) from core_providers where kind = 'screen'))
              = array['Overview', 'Projects', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report', 'Funding'],
            'in the website''s menu order, under the Projects area');
set role authenticated;

-- ===================================================================== Construction
select pj_as('pm_director');
select t_ok(pj_screens() = array['Board report', 'Change orders', 'Funding', 'Overview', 'Pay applications', 'Projects', 'RFIs and submittals'],
            'The Director of Construction gets all seven screens');
select t_ok(t_allowed(capital_app_overview()) and (capital_app_overview() #>> '{totals,projects}')::int = (select count(*) from capital_projects)
              and pj_n(capital_app_overview(), 'propositions') = (select count(*) from funding_sources),
            'Overview shows the bond program by proposition and every project');
select t_ok((capital_app_overview() #>> '{totals,authorized}')::numeric = (select sum(authorized) from program_summary)
              and (capital_app_overview() #>> '{totals,spent}')::numeric = (select sum(spent) from program_summary),
            'with the same totals the website adds up');
select t_ok((capital_app_overview() #>> '{waiting,change_orders}')::int = (select count(*) from change_orders where status = 'Pending approval'),
            'and says what is waiting');
select t_ok(t_allowed(capital_app_projects()) and pj_n(capital_app_projects(), 'projects') = (select count(*) from capital_projects)
              and (capital_app_projects() ->> 'may_add')::boolean and pj_n(capital_app_projects(), 'programs') > 0
              and pj_n(capital_app_projects(), 'delivery_methods') > 0 and pj_n(capital_app_projects(), 'campuses') > 0,
            'Projects lists every project, and gives the director the choices to add one');
select t_ok(t_allowed(capital_app_project('CP-DEMO1')) and pj_n(capital_app_project('CP-DEMO1'), 'lines') = (select count(*) from project_cost_summary where project = 'CP-DEMO1')
              and pj_n(capital_app_project('CP-DEMO1'), 'contracts') = (select count(*) from construction_contract_status where project = 'CP-DEMO1')
              and pj_n(capital_app_project('CP-DEMO1'), 'rfis') = (select count(*) from rfis where project = 'CP-DEMO1')
              and pj_n(capital_app_project('CP-DEMO1') -> 'contracts' -> 0, 'lines') = (select count(*) from sov_lines where cc = capital_app_project('CP-DEMO1') #>> '{contracts,0,id}'),
            'A project opens with its budget lines, contracts and schedule of values, and its RFIs');
select t_ok(not t_allowed(capital_app_project('NO-SUCH')), 'A project that is not in the district is refused');
select t_ok(t_allowed(capital_app_change_orders()) and pj_n(capital_app_change_orders(), 'change_orders') = (select count(*) from change_orders)
              and (capital_app_change_orders() ->> 'waiting')::int = (select count(*) from change_orders where status = 'Pending approval'),
            'Change orders lists every change order and what waits for approval');
select t_ok((select bool_and(x ->> 'next' like 'Waiting on %') from jsonb_array_elements(capital_app_change_orders() -> 'change_orders') x
              where x ->> 'status' = 'Pending approval'),
            'and names who approves a waiting one');
select t_ok(t_allowed(capital_app_pay_apps()) and pj_n(capital_app_pay_apps(), 'pay_apps') = (select count(*) from pay_apps)
              and pj_n(capital_app_pay_apps(), 'contracts') = (select count(*) from construction_contract_status),
            'Pay applications lists every pay application and contract');
select t_ok(t_allowed(capital_app_rfis()) and pj_n(capital_app_rfis(), 'rfis') = (select count(*) from rfis)
              and pj_n(capital_app_rfis(), 'submittals') = (select count(*) from submittals)
              and (capital_app_rfis() ->> 'overdue_rfis')::int = (select count(*) from rfis where status = 'Open' and due_on < current_date),
            'RFIs and submittals lists them all, with what is overdue');
select t_ok(t_allowed(capital_app_board_report()) and pj_n(capital_app_board_report(), 'sections') > 0
              and capital_app_board_report() ->> 'month' = (select max(month)::text from board_report_items),
            'The board report opens on the latest month with anything to report');
select t_ok((select bool_and(i ->> 'project' is not null) from jsonb_array_elements(
               capital_app_board_report((select min(month) from board_report_items)) -> 'sections') s, jsonb_array_elements(s -> 'items') i)
              and capital_app_board_report((select min(month) from board_report_items)) ->> 'month' = (select min(month)::text from board_report_items),
            'and opens any month asked for');
select t_ok(t_allowed(capital_app_funding()) and pj_n(capital_app_funding(), 'sales') = (select count(*) from bond_series)
              and pj_n(capital_app_funding(), 'sources') = (select count(*) from funding_sources)
              and capital_app_funding() ->> 'record_sale' like '%Open it on the website to do this.',
            'Funding shows programs, propositions and bond sales; recording a sale is on the website');

-- ===================================================================== Accounts Payable
select pj_as('bo_ap_manager');
select t_ok(pj_screens() = array['Board report', 'Funding', 'Pay applications', 'Projects'],
            'The AP Manager gets Projects, Pay applications, Board report and Funding, as on the website''s menu');
select t_ok(t_allowed(capital_app_pay_apps()) and pj_n(capital_app_pay_apps(), 'pay_apps') = (select count(*) from pay_apps)
              and not (capital_app_pay_apps() ->> 'may_enter')::boolean,
            'and reads the pay applications the website shows them, without entering one');
select t_ok(not (capital_app_projects() ->> 'may_add')::boolean and pj_n(capital_app_projects(), 'programs') = 0,
            'They may not add a project, so the phone gets no form choices');
select t_ok(not (capital_app_rfis() ->> 'may_log')::boolean and pj_n(capital_app_rfis(), 'projects') = 0,
            'and may not log an RFI or submittal');

-- ===================================================================== Not Construction or Business and Finance
select pj_as('wo_tech');
select t_ok(pj_screens() = '{}', 'A Maintenance technician gets none of the Projects screens');
select t_ok(not t_allowed(capital_app_overview()) and not t_allowed(capital_app_projects()) and not t_allowed(capital_app_project('CP-DEMO1'))
              and not t_allowed(capital_app_change_orders()) and not t_allowed(capital_app_pay_apps()) and not t_allowed(capital_app_rfis())
              and not t_allowed(capital_app_board_report()) and not t_allowed(capital_app_funding()),
            'and every reader refuses them');
select t_ok(capital_app_overview() ->> 'reason' like '%Construction and Business and Finance staff.%' and capital_app_overview() -> 'projects' is null,
            'saying who it is for, with no rows');
select t_ok((select count(*) from capital_projects) = 0 and (select count(*) from pay_apps) = 0,
            'which is what the website shows them too');
select pj_as('hr_employee');
select t_ok(pj_screens() = '{}' and not t_allowed(capital_app_rfis()), 'An employee gets no Projects screen and no RFIs');

-- ===================================================================== The superintendent
select pj_as('supt_projects');
select t_ok(cardinality(pj_screens()) = 7 and t_allowed(capital_app_funding()), 'The superintendent reads every Projects screen');

-- ===================================================================== A pay application opens the phone's Face ID card
select pj_as('pm_manager');
select (submit_pay_app(:'ae', (date_trunc('month', current_date) - interval '1 day')::date,
          (select jsonb_agg(jsonb_build_object('sov_line', s.id, 'this_period', 40000)) from sov_lines s where s.cc = :'ae' and s.line_no = 2))) ->> 'id' as pa \gset
select t_ok((select x -> 'decide' from jsonb_array_elements(capital_app_pay_apps() -> 'pay_apps') x where x ->> 'id' = :'pa') = 'null'::jsonb,
            'Whoever entered a pay application gets no step to certify it');
select pj_as('pm_chief');
select t_ok((select x #>> '{decide,key}' from jsonb_array_elements(capital_app_pay_apps() -> 'pay_apps') x where x ->> 'id' = :'pa') = 'Certify:' || :'pa'
              and (select x #>> '{decide,source}' from jsonb_array_elements(capital_app_pay_apps() -> 'pay_apps') x where x ->> 'id' = :'pa') = 'capital.pay_apps',
            'A construction manager''s row carries Certify, the same to-do as their list');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'capital.pay_apps' and x ->> 'key' = 'Certify:' || :'pa'),
            'which is on their list, so the phone opens the card it already has');
select t_ok((select x ->> 'next' from jsonb_array_elements(capital_app_project('CP-DEMO2') -> 'pay_apps') x where x ->> 'id' = :'pa') like 'Waiting on % to certify%',
            'The project''s own list says who certifies it next');
select pj_as('bo_ap_manager');
select t_ok((select x -> 'decide' from jsonb_array_elements(capital_app_pay_apps() -> 'pay_apps') x where x ->> 'id' = :'pa') = 'null'::jsonb,
            'Accounts Payable reads it, with no step to take');

-- ===================================================================== The forms run the stack's own functions
select pj_as('pm_manager');
select t_ok((capital_app_rfis() ->> 'may_log')::boolean and pj_n(capital_app_rfis(), 'projects') = (select count(*) from capital_projects),
            'The project manager may log RFIs and submittals, with each project to pick');
select (save_rfi('CP-DEMO1', 'Canopy column base plate', 'Confirm anchor bolt pattern at the new canopy columns.', current_date + 5, 'Engineer',
                 (select x ->> 'cc' from jsonb_array_elements(capital_app_rfis() -> 'projects') x where x ->> 'id' = 'CP-DEMO1'), false, true)) ->> 'id' as rfi \gset
select t_ok((select x ->> 'ball_in_court' from jsonb_array_elements(capital_app_rfis() -> 'rfis') x where x ->> 'id' = :'rfi') = 'Engineer',
            'A new RFI shows at once, with who has the ball');
select t_ok(t_allowed(answer_rfi(:'rfi', 'Use the 4-bolt pattern on S-501.', false)), 'Answering it runs answer_rfi');
select t_ok((select x ->> 'status' from jsonb_array_elements(capital_app_rfis() -> 'rfis') x where x ->> 'id' = :'rfi') = 'Answered',
            'and the answer shows on the list');
select (save_submittal('CP-DEMO1', '10 14 00', 'Exterior signage', current_date + 10, null)) ->> 'id' as sub \gset
select t_ok(t_allowed(review_submittal(:'sub', 'Revise and resubmit', 'Match the district''s sign standard.')), 'A submittal is logged and reviewed');
select t_ok((select x ->> 'ball_in_court' from jsonb_array_elements(capital_app_rfis() -> 'submittals') x where x ->> 'id' = :'sub') = 'Contractor',
            'and goes back to the contractor');
select pj_as('bo_ap_manager');
select t_ok(not t_allowed(save_rfi('CP-DEMO1', 'x', 'y')), 'Accounts Payable''s RFI is refused by save_rfi itself');
select pj_as('pm_director');
select t_ok(t_allowed(save_capital_project((capital_app_projects() #>> '{programs,0,id}'), 'Pecan Grove playground shade',
                                           (capital_app_projects() #>> '{campuses,0,key}'), (capital_app_projects() #>> '{delivery_methods,0}'))),
            'The director adds a project with the choices the phone was given');
select t_ok(exists (select 1 from jsonb_array_elements(capital_app_projects() -> 'projects') x where x ->> 'name' = 'Pecan Grove playground shade'),
            'and it is in the list');
reset role;
