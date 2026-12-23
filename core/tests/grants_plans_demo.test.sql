-- Grants counted right and kept once, plans on paper and in public (migrations 0357 and 0365), on the demo district.
-- Run from the repo root:  core/tests/run.sh core/tests/grants_plans_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_planning.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('gp' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('gp' || key)::uuid, key from demo_personas where person is not null;
create function gp_as(p_persona text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('gp' || p_persona)::uuid::text, false) $$;
-- A posted cost: the entry someone else drafted, on an account of the grant's fund
create function gp_cost(p_id text, p_account text, p_on date, p_amount numeric, p_source text default 'TEST') returns void language plpgsql security definer as $$
begin
  insert into journal_entries (id, entry_date, period, source, description, status) values (p_id, p_on, date_trunc('month', p_on)::date, p_source, 'Test cost', 'Draft');
  insert into journal_lines (entry, account, fund, debit, credit) values (p_id, t_rec('account_code', p_account), '211', greatest(p_amount, 0), greatest(-p_amount, 0)), (p_id, t_rec('account_code', 'GP-AP'), '211', greatest(-p_amount, 0), greatest(p_amount, 0));
  update journal_entries set status = 'Posted', posted_at = now() where id = p_id;
end $$;
create function gp_n(p jsonb, k text) returns numeric language sql as $$ select (p ->> k)::numeric $$;
create temporary table gp (k text primary key, v text);
grant all on gp to authenticated;
select period_start as p0, period_end as p1 from grants where id = 'TITLE-I-DEMO' \gset

set role authenticated;
-- ===== The account keeps its award year =====
select gp_as('bo_ap_manager');
select t_ok(t_allowed(save_account_code('GP-SUP', 'Title I supplies', '211', '11', '6399', '101', '24', '00')), 'A grant account without an award year still saves');
select t_ok(t_allowed(save_account_code('GP-AP', 'Title I payables', '211', '00', '2110', '999', '99', '00')), 'and the payables behind it');
select t_ok((save_account_code('GP-SUP6', 'Title I supplies, 2026 award', '211', '11', '6399', '101', '24', '00', p_year => '6') ->> 'code') = '211-11-6399.00-101-624', 'An award year is kept, and the state code shows it in its place');
select t_ok(t_allowed(save_account_code('GP-SUP7', 'Title I supplies, 2027 award', '211', '11', '6399', '101', '24', '00', p_year => '7')), 'and a second account is the next year''s');
select t_ok((save_account_code('GP-BAD', 'x', '211', '11', '6399', '101', '24', '00', p_year => '26') ->> 'reason') like 'The award year is one digit%', 'Two digits are refused with the reason');

-- ===== Defect 1: a reversal takes the entry off once, not twice =====
reset role;
select gp_cost('GP-1', 'GP-SUP', current_date - 3, 5000), gp_cost('GP-2', 'GP-SUP', current_date - 3, 1000);
set role authenticated;
select gp_as('bo_ap_manager');
select t_ok(gp_n(grant_reimbursement('TITLE-I-DEMO'), 'spent') = 6000, 'Two costs, $5,000 and $1,000: $6,000 spent');
select t_ok(t_allowed(reverse_journal_entry('GP-2', 'Entered twice')), 'The $1,000 entry is reversed');
select t_ok(gp_n(grant_reimbursement('TITLE-I-DEMO'), 'spent') = 5000, 'and $5,000 is left: the reversal takes $1,000 off, once');
select t_ok((select sum(actual) from grant_budget_to_actual('TITLE-I-DEMO')) = 5000, 'Budget to actual says the same');
select t_ok(jsonb_array_length(grant_costs('TITLE-I-DEMO') -> 'rows') = 3, 'The three entries behind the number open from it');
select t_ok((select count(*) from jsonb_array_elements(business_app_screen('Grants') #> '{sections,0,rows}') g, jsonb_array_elements(g -> 'lines') l where g ->> 'id' like '%TITLE-I-DEMO' and l ->> 'title' like 'Entry %') = 3, 'and the phone''s award holds the same three (0375)');
select t_ok(not t_allowed(reverse_journal_entry('GP-2', 'again')), 'An entry is reversed once');

-- ===== The year-end closing entry is not money given back =====
reset role;
select gp_cost('GP-CLOSE', 'GP-SUP', current_date - 1, -5000, 'year_end_close:2026');
set role authenticated;
select gp_as('bo_ap_manager');
select t_ok(gp_n(grant_reimbursement('TITLE-I-DEMO'), 'spent') = 5000, 'Closing the fiscal year leaves the award''s spending where it was');

-- ===== Defect 2: two award years in one fund =====
select t_ok((save_grant('TITLE-I-PRIOR', 'Title I, Part A, the year before', '211', 'Federal through the state', :'p0'::date - 365, :'p0'::date + 91, 400000) ->> 'reason') like 'TITLE-I-DEMO (%) is in fund 211 for some of the same days%give it its award year%',
  'A second award over the same days is refused in plain words, and says what to do first');
select t_ok(t_allowed(save_grant('TITLE-I-NEXT', 'Title I, Part A, a later year', '211', 'Federal through the state', :'p1'::date + 1, :'p1'::date + 300, 400000)), 'An award that starts after the first one ends needs nothing');
select t_ok(t_allowed(save_grant('TITLE-I-DEMO', 'Title I, Part A (demo)', '211', 'Federal through the state', :'p0', :'p1', 450000, 'Texas Education Agency (demo)', '84.010A', 'DEMO-2027-TITLE-I', p_budget => '{"6100": 300000}', p_year_code => '7')), 'The first award takes award year 7');
select t_ok((save_grant('TITLE-I-PRIOR', 'Title I, Part A, the year before', '211', 'Federal through the state', :'p0'::date - 365, :'p0'::date + 400, 400000, p_year_code => '7') ->> 'reason') like '%has award year 7. Give this one a different year.%', 'The same year twice is refused');
select t_ok(t_allowed(save_grant('TITLE-I-PRIOR', 'Title I, Part A, the year before', '211', 'Federal through the state', :'p0'::date - 365, :'p0'::date + 400, 400000, p_year_code => '6')), 'and year 6 is recorded beside it');
reset role;
select gp_cost('GP-6', 'GP-SUP6', current_date - 2, 700), gp_cost('GP-7', 'GP-SUP7', current_date - 2, 300);
set role authenticated;
select gp_as('bo_ap_manager');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'spent') = 700 and gp_n(grant_reimbursement('TITLE-I-DEMO'), 'spent') = 300, 'Each year''s spending is told apart by the year on its account');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'no_award') = 5000 and gp_n(grant_reimbursement('TITLE-I-DEMO'), 'no_award') = 5000, 'A cost on an account with no year is on neither, and both worksheets say how much');
select t_ok((select count(*) from jsonb_array_elements(grant_costs('TITLE-I-DEMO', false) -> 'rows') x where x ->> 'account' = 'GP-SUP') = 3, 'and which entries');
select t_ok((select count(*) from jsonb_array_elements(business_app_screen('Grants') #> '{sections,0,rows}') g, jsonb_array_elements(g -> 'lines') l where g ->> 'id' like '%TITLE-I-DEMO' and l ->> 'title' like 'Counted on no award%') >= 3, 'on the phone too');
select t_ok(t_allowed(save_account_code('GP-SUP', 'Title I supplies', '211', '11', '6399', '101', '24', '00', p_year => '6')), 'Finance gives the account its year');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'spent') = 5700 and gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'no_award') = 0, 'and the cost moves to that year''s award');
select t_ok((save_account_code('GP-SUP', 'Title I supplies', '211', '11', '6399', '101', '24', '00', p_year => '7') ->> 'reason') like '%already has entries for award year 6%', 'An account that has been spent from does not change years');
select t_ok((save_account_code('GP-SUP', 'Title I supplies, renamed', '211', '11', '6399', '101', '24', '00') ->> 'year') = '6', 'Saving it from a screen that says nothing about the year keeps the year');
-- a reversal posted in the later year belongs to the year of the entry it reverses
select t_ok(t_allowed(reverse_journal_entry('GP-6', 'Wrong award')), 'A cost of the earlier award is reversed today');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'spent') = 5000 and gp_n(grant_reimbursement('TITLE-I-DEMO'), 'spent') = 300, 'A reversal counts against its own award');
reset role;
select gp_cost('GP-OLD', 'GP-SUP6', :'p0'::date - 200, 2000);
set role authenticated;
select gp_as('bo_ap_manager');
select t_ok(t_allowed(reverse_journal_entry('GP-OLD', 'Not allowable')), 'A cost from before the later award began is reversed today');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'spent') = 5000, 'however late it is posted');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'request_now') = 5000, 'What was spent can be requested');
select t_ok(t_allowed(request_grant_draw('TITLE-I-PRIOR', current_date, 5000)), 'and is');
select t_ok(t_allowed(reverse_journal_entry('GP-1', 'Not allowable')), 'A cost is reversed after it was requested');
select t_ok(gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'requested_over') = 5000 and gp_n(grant_reimbursement('TITLE-I-PRIOR'), 'request_now') = 0, 'A cost reversed after the request shows as requested over, not as zero');
select t_ok((purchase_thresholds_for(t_rec('account_code', 'GP-SUP7')) ->> 'grant') = 'TITLE-I-DEMO' and (purchase_thresholds_for(t_rec('account_code', 'GP-SUP6')) ->> 'grant') = 'TITLE-I-PRIOR', 'A purchase finds its own year''s award');
reset role;
select t_ok(_grant_of_account('GP-SUP7') = 'Title I, Part A (demo)' and _grant_of_account('GP-SUP6') = 'Title I, Part A, the year before', 'and a time record names the right one');
-- two programs in one fund in one year, by the local code
set role authenticated;
select gp_as('bo_ap_manager');
select t_ok(t_allowed(save_grant('ODD-A', 'Program A', '289', 'Federal', :'p0', :'p1', 1000, p_year_code => '7', p_local_code => '01')), 'A program with its own local code');
select t_ok(not t_allowed(save_grant('ODD-B', 'Program B', '289', 'Federal', :'p0', :'p1', 1000, p_year_code => '7')), 'A second program in the same fund and year needs one too');
select t_ok(t_allowed(save_grant('ODD-B', 'Program B', '289', 'Federal', :'p0', :'p1', 1000, p_year_code => '7', p_local_code => '02')), 'Two programs in one fund and year are told apart by the local code');
reset role;
select t_ok(_award_for('289', '7', '02', current_date) = 'ODD-B' and _award_for('289', '7', '00', current_date) is null and _award_for('289', null, null, current_date) is null, 'and an account with no local code is on neither');
set role authenticated;
select gp_as('bo_ap_clerk');
select t_ok(not t_allowed(save_grant('CLERK-1', 'x', '224', 'Federal', current_date, current_date + 9, 5)), 'A clerk still sets up no award');
select gp_as('planning_federal');
select t_ok(not t_allowed(grant_reimbursement('TITLE-I-DEMO')) and not t_allowed(grant_costs('TITLE-I-DEMO')), 'and Federal Programs still does not read the ledger');

-- ===== One record =====
select t_ok(jsonb_array_length(fp_grant_list() -> 'awards') = 5, 'Every award Business and Finance saved is offered to Federal Programs');
insert into gp select 'g', x ->> 'id' from jsonb_array_elements(fp_grant_list() -> 'grants') x where x ->> 'name' = 'Title I, Part A';
insert into gp select 'was', fp_grant((select v::uuid from gp where k = 'g')) ->> 'current';
select t_ok((fp_save_grant((select v::uuid from gp where k = 'g'), '{"name":"Title I, Part A","program":"Title I, Part A","school_year":"2026-27","grant_ref":"NO-SUCH"}') ->> 'reason') like 'Business and Finance has no award NO-SUCH%', 'An award that does not exist is not typed in');
select t_ok(t_allowed(fp_save_grant((select v::uuid from gp where k = 'g'), '{"name":"Title I, Part A","program":"Title I, Part A","school_year":"2026-27","grant_ref":"TITLE-I-DEMO","award":"1"}')), 'Federal Programs points its record at the award');
select fp_grant((select v::uuid from gp where k = 'g')) as g \gset
select t_ok((:'g'::jsonb ->> 'current')::numeric = 450000 and :'g'::jsonb ->> 'identifier' = 'DEMO-2027-TITLE-I' and (:'g'::jsonb ->> 'period_end')::date = :'p1', 'The amount, number and period are the award''s, and what was sent for them is ignored');
select t_ok((:'g'::jsonb ->> 'award')::numeric + (select sum((x ->> 'change')::numeric) from jsonb_array_elements(:'g'::jsonb -> 'amendments') x) = 450000 and (:'g'::jsonb ->> 'award')::numeric = 612000, 'What was entered before is kept, with the difference listed');
select t_ok((fp_save_grant(null, '{"name":"Copy","program":"Title I, Part A","school_year":"2026-27","grant_ref":"TITLE-I-DEMO"}') ->> 'reason') like 'Award TITLE-I-DEMO already has a grant record%', 'One award, one record');
select t_ok((fp_add_amendment((select v::uuid from gp where k = 'g'), current_date, 5) ->> 'reason') like 'This award is kept in Business and Finance%', 'An amendment is not typed a second time');
select gp_as('bo_ap_manager');
select t_ok((select x ->> 'award' = 'TITLE-I-DEMO' and x ->> 'director_name' = 'Rosa Delgado' from jsonb_array_elements(finance_grant_records() -> 'records') x where x ->> 'record' = (select v from gp where k = 'g')), 'Business and Finance sees the record and who answers for it');
select t_ok(t_allowed(save_grant('TITLE-I-DEMO', 'Title I, Part A (demo)', '211', 'Federal through the state', :'p0', :'p1', 460000, 'Texas Education Agency (demo)', '84.010A', 'DEMO-2027-TITLE-I', p_budget => '{"6100": 300000}', p_year_code => '7')), 'The award grows by $10,000');
select gp_as('planning_federal');
select t_ok((fp_grant((select v::uuid from gp where k = 'g')) ->> 'current')::numeric = 460000, 'and the grant record grows with it');
-- the other way round: the record first, the award from it
insert into gp select 'n', fp_save_grant(null, '{"name":"Title II, Part A","program":"Title II, Part A","school_year":"2026-27","agency":"Texas Education Agency","award":"90000"}') ->> 'id';
select gp_as('bo_ap_manager');
select t_ok(exists (select 1 from jsonb_array_elements(finance_grant_records() -> 'records') x where x ->> 'record' = (select v from gp where k = 'n') and x ->> 'award' is null and (x ->> 'amount')::numeric = 90000), 'A record started in Federal Programs is offered to Business and Finance, filled in');
select t_ok(t_allowed(save_grant('TITLE-II', 'Title II, Part A', '255', 'Federal through the state', :'p0', :'p1', 91000, p_award_number => 'T2-1', p_record => (select v::uuid from gp where k = 'n'))), 'and the award is set up from it');
select gp_as('planning_federal');
select t_ok((select x ->> 'grant_ref' = 'TITLE-II' and x ->> 'identifier' = 'T2-1' and (x ->> 'current')::numeric = 91000 from fp_grant((select v::uuid from gp where k = 'n')) x), 'Federal Programs did nothing, and its record has the award');
-- the phone
select planning_app_screen('Grants', jsonb_build_object('grant', (select v from gp where k = 'g'))) as s \gset
select t_ok(:'s'::jsonb::text like '%Award, from Business and Finance%' and :'s'::jsonb::text not like '%Record an amendment%' and :'s'::jsonb::text not like '%not connected%', 'The phone shows where the award comes from');
select t_ok(planning_app_screen('Grants')::text like '%Awards with no grant record yet%', 'and offers the awards without a record');
select gp_as('bo_finance_chief');
select business_app_screen('Grants') as s \gset
select t_ok(jsonb_path_query_array(:'s'::jsonb, '$.sections[*].rows[*] ? (@.id == "TITLE-I-DEMO").facts') @> '[["Who answers for it", "Rosa Delgado"]]' or :'s'::jsonb::text like '%["Who answers for it", "Rosa Delgado"]%', 'On the phone the award names its grant record and who answers for it');
select t_ok(:'s'::jsonb::text like '%["Spent to date", "$%' and :'s'::jsonb::text like '%["Can be requested now", "$%', 'and shows what was spent and what can be requested, as the worksheet does');
select t_ok(jsonb_path_exists(:'s'::jsonb, '$.sections[*].rows[*] ? (@.id == "TITLE-I-DEMO").open ? (@.stack == "planning_funding")'), 'and opens it, for whoever may');
reset role;
select t_ok((select count(*) from event_inbox where status = 'Failed') = 0, 'No hand-off failed');

-- ===== A plan on paper =====
select id as dplan from pf_plans where kind = 'District' and status = 'Approved' \gset
select id as cplan from pf_plans where kind = 'Campus' and status = 'Submitted' \gset
set role authenticated;
select gp_as('planning_director');
select pf_plan_paper(:'dplan') as paper \gset
select t_ok(t_allowed(:'paper'::jsonb) and (select array_agg(distinct x ->> 'k') from jsonb_array_elements(:'paper'::jsonb -> 'blocks') x) @> '{h1,h2,h3,h4,p,facts,note}' and :'paper'::jsonb::text like '%Goal 1. %' and :'paper'::jsonb::text like '%Strategy 1.1.1%',
  'An approved plan prints whole: findings, goals, objectives, strategies and planned money');
select t_ok(:'paper'::jsonb::text like '%Fingerprint%' and :'paper'::jsonb::text like '%It does not decide whether the plan meets the law%' and :'paper'::jsonb::text not ilike '%is compliant%', 'with its fingerprint, and it never says the plan is compliant');
select t_ok((pf_plan_paper(:'cplan') ->> 'reason') like 'A plan prints once it is approved%', 'A plan that is not approved does not print as one');

-- ===== In public =====
select t_ok((public_plans((select slug from organizations where id = current_org())) -> 'plans') = '[]', 'Nothing is public until a person puts it there');
select t_ok((pf_publish_plan(:'cplan', true) ->> 'reason') like 'Only an approved, sealed plan%', 'A plan waiting for approval never goes public');
select t_ok((pf_publish_plan(:'dplan', false) ->> 'reason') like 'Read the plan first%', 'Someone says they read it for students first');
select gp_as('planning_specialist');
select t_ok(not t_allowed(pf_publish_plan(:'dplan', true)), 'A Specialist does not publish');
select gp_as('planning_principal');
select t_ok(not t_allowed(pf_publish_plan(:'dplan', true)), 'and neither does a principal');
reset role;
-- a student's name in a sealed plan: put there the way a careless draft would have
select first_name || ' ' || last_name as kid from students where org_id = 'a0000000-0000-0000-0000-000000000001' and last_name ~ '^[A-Z][a-z]+$' and first_name ~ '^[A-Z][a-z]+$' limit 1 \gset
alter table pf_needs disable trigger pf_needs_sealed;
insert into pf_needs (plan, category, kind, statement, data_source) values (:'dplan', 'Other', 'Need', 'Reading help worked for ' || :'kid' || ' last spring.', 'Teacher note');
set role authenticated;
select gp_as('planning_director');
select t_ok((pf_publish_plan(:'dplan', true) ->> 'reason') like '%a person''s name to take out (' || :'kid' || ')%', 'A plan with a student''s name in it is refused, and says which words');
reset role;
select t_ok(not exists (select 1 from audit_log where action = 'planning.plan.publish' and audit_log::text like '%' || :'kid' || '%'), 'and the name is not copied into the log');
delete from pf_needs where plan = :'dplan' and statement like 'Reading help worked%';
alter table pf_needs enable trigger pf_needs_sealed;
select t_ok(_pf_private_words('Write to a.b@c.org') like 'an email address%' and _pf_private_words('Student 1002451 improved') like 'a long number%' and _pf_private_words('We will spend $1,250,000 in 2026-27') is null and _pf_private_words(lower(:'kid')) is null, 'An address or an id number is caught too; money, years and ordinary words are not');
set role authenticated;
select gp_as('planning_director');
select pf_publish_plan(:'dplan', true) as pub \gset
select t_ok(t_allowed(:'pub'::jsonb), 'Planning and Accountability puts the district plan on the page');
select slug from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset
select pf_plan_more(:'dplan') as more \gset
select t_ok((:'more'::jsonb #>> '{public,url}') like '%/#/d/' || :'slug' || '/plans/plan/%', 'The plan shows its public address');
reset role;
select set_config('request.jwt.claim.sub', '', false);
do $$ begin if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon; end if; end $$;
set role anon;
select public_plans(:'slug', (:'pub'::jsonb ->> 'id')::uuid) as seen \gset
reset role;
select t_ok(jsonb_array_length(:'seen'::jsonb -> 'plans') = 1 and :'seen'::jsonb #>> '{plan,title}' is not null, 'Anyone reads it, with no sign-in');
select t_ok(not exists (select 1 from people p where length(p.full_name) > 5 and p.org_id = 'a0000000-0000-0000-0000-000000000001' and strpos(:'seen', p.full_name) > 0), 'No person''s name is on it: staff are shown by job title');
select t_ok(:'seen' not like '%Action steps%' and :'seen' not like '%Fingerprint%' and not exists (select 1 from pf_actions a where strpos(:'seen', a.title) > 0), 'and no action step');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(exists (select 1 from jsonb_array_elements(_district_portals() -> 'portals') x where x ->> 'key' = 'plans' and (x ->> 'open')::boolean), 'The district''s page lists it');
set role authenticated;
select gp_as('planning_director');
insert into gp select 'v2', pf_revise_plan(:'dplan') ->> 'id';
select t_ok(jsonb_array_length(public_plans(:'slug') -> 'plans') = 1, 'A new version in draft changes nothing on the page');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(t_allowed(pf_submit_plan((select v::uuid from gp where k = 'v2'))), 'Version 2 is submitted');
select gp_as('supt_planning_funding');
select t_ok(t_allowed(pf_decide_plan((select v::uuid from gp where k = 'v2'), true)), 'and approved by someone else');
select gp_as('planning_director');
select t_ok(jsonb_array_length(public_plans(:'slug') -> 'plans') = 0, 'The old version comes off the page, and the new one waits for a person');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((pf_plan_more((select v::uuid from gp where k = 'v2')) ->> 'was_public')::boolean, 'The plan says so');
select t_ok(t_allowed(pf_publish_plan((select v::uuid from gp where k = 'v2'), true)), 'The new version goes on');
select t_ok(planning_app_screen('Plans', jsonb_build_object('plan', (select v from gp where k = 'v2')))::text like '%Take it off the public page%', 'The phone offers the same steps');
select t_ok(not t_allowed(pf_unpublish_plan((select v::uuid from gp where k = 'v2'), '')), 'Taking it off needs a reason');
select t_ok(t_allowed(pf_unpublish_plan((select v::uuid from gp where k = 'v2'), 'A number was wrong')), 'and it comes off');

-- ===== Last year's plan from a sheet =====
select gp_as('planning_director');
create temporary table sheet as select jsonb_build_array(
  jsonb_build_object('plan_for', 'District', 'school_year', '2027-28', 'goal', 'Every student reads on grade level', 'objective', 'Raise grade 3 reading from 58 to 66 percent.', 'unit', '%', 'baseline', '58%', 'target', '66', 'strategy', 'Daily small-group reading.', 'strategy_owner_email', 'gone@district.example', 'action_step', 'Set the schedule', 'action_due', '2027-09-10'),
  jsonb_build_object('plan_for', 'District', 'school_year', '2027-28', 'goal', 'Every student reads on grade level', 'objective', 'Raise grade 3 reading from 58 to 66 percent.', 'strategy', 'Daily small-group reading.', 'action_step', 'Train the tutors'),
  jsonb_build_object('plan_for', 'Riverbend Elementary', 'school_year', '2027-28', 'goal', 'Families come to school'),
  jsonb_build_object('plan_for', 'No Such Campus', 'school_year', '2027-28', 'goal', 'x goal')) as rows;
grant select on sheet to authenticated;
select import_rows('planning_plans', (select rows from sheet), true) as got \gset
select t_ok(not t_allowed(:'got'::jsonb) and :'got' like '%There is no No Such Campus%' and (select count(*) from jsonb_array_elements(:'got'::jsonb -> 'results') x where (x ->> 'ok')::boolean) = 3, 'A campus that does not exist is named, and nothing loads until it is fixed');
select import_rows('planning_plans', (select rows - 3 from sheet), true) as got \gset
reset role;
select id as nplan from pf_plans where school_year = '2027-28' and kind = 'District' \gset
select t_ok((select status from pf_plans where id = :'nplan') = 'Draft' and (select count(*) from pf_goals where plan = :'nplan') = 1 and (select count(*) from pf_actions a where _pf_plan_of('strategy', a.strategy) = :'nplan') = 2, 'They make one draft: one goal, one strategy, two action steps');
select t_ok((select baseline from pf_objectives o join pf_goals g on g.id = o.goal where g.plan = :'nplan') = 58 and :'got' like '%No current staff member has gone@district.example%', 'A percent sign is read as a number, and an owner who left is left blank and said');
set role authenticated;
select gp_as('planning_director');
select import_rows('planning_plans', (select rows - 3 from sheet), true) as got2 \gset
reset role;
select t_ok((select count(*) from pf_goals where plan = :'nplan') = 1 and :'got2' like '%Already in the draft%', 'Loading it again adds nothing');
set role authenticated;
select t_ok(import_rows('planning_plans', jsonb_build_array(jsonb_build_object('plan_for', 'District', 'school_year', '2027-28', 'goal', 'Help ' || :'kid' || ' read')))::text like '%A plan names no student%', 'A row that names a student is refused');
select t_ok(import_rows('planning_plans', jsonb_build_array(jsonb_build_object('plan_for', 'District', 'school_year', '2026-27', 'goal', 'Anything new')))::text like '%approved and sealed%', 'An approved plan is never written to');
select gp_as('planning_principal');
select t_ok(import_rows('planning_plans', jsonb_build_array(jsonb_build_object('plan_for', 'District', 'school_year', '2028-29', 'goal', 'Anything new')))::text like '%started by Planning and Accountability%', 'A principal does not load the district plan');

-- ===== Reminders =====
reset role;
delete from notifications where topic = 'federal_programs.due';
select t_ok(_fp_remind() > 0, 'People hear about what is due soon and what is late');
select t_ok((select count(*) from notifications where topic = 'federal_programs.due') = (select count(distinct person) from fp_reminders), 'in one message each');
select t_ok(not exists (select 1 from fp_reminders m join fp_requirements r on r.id = m.requirement where r.status in ('Accepted', 'Submitted', 'Not applicable')), 'and not about what is already done or waiting for review');
select t_ok((select bool_and(m.person = coalesce(r.responsible, m.person)) from fp_reminders m join fp_requirements r on r.id = m.requirement), 'Each goes to the person who owns it');
select t_ok(_fp_remind() = 0, 'The same morning again sends nothing');
update fp_reminders set sent_on = sent_on - 7;
select t_ok(_fp_remind() > 0 and not exists (select 1 from fp_reminders where flag = 'Due soon' and sent_on = _pf_today()), 'A week later only what is late is said again');
update settings set value = 'false' where key = 'federal_reminders_on' and org_id = current_org();
update fp_reminders set sent_on = sent_on - 30;
select t_ok(_fp_remind() = 0, 'A district can turn them off');
select t_ok(not exists (select 1 from notifications n where topic = 'federal_programs.due' and strpos(n.body || n.title, :'kid') > 0), 'No student is named in one');

-- ===== One download =====
set role authenticated;
select gp_as('planning_federal');
select fp_package((select v::uuid from gp where k = 'g')) as pack \gset
select t_ok(t_allowed(:'pack'::jsonb) and jsonb_array_length(:'pack'::jsonb -> 'files') >= 5 and (select count(distinct x ->> 'name') = count(*) from jsonb_array_elements(:'pack'::jsonb -> 'files') x), 'The package holds the list and names every file, no two the same');
select t_ok((select bool_and(x ->> 'name' ~ '^[0-9]{2,3} [^/]+/[0-9]{2} [^/]+$' and x ->> 'name' not like '%..%') from jsonb_array_elements(:'pack'::jsonb -> 'files') x), 'Each file is in its requirement''s folder, under a name any computer takes');
select t_ok(:'pack' like '%It is not a finding that the district met the law%' and :'pack' like '%SHA-256%', 'The list says what it is, with each file''s fingerprint');
select t_ok(planning_app_screen('Grants', jsonb_build_object('grant', (select v from gp where k = 'g'), 'package', true))::text like '%Share the list and its files%', 'The phone offers it too');
select gp_as('planning_principal');
select t_ok(not t_allowed(fp_package((select v::uuid from gp where k = 'g'))), 'A principal does not take the whole package');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'federal.package'), 'Each download is in the log');
select t_ok((select count(*) from event_inbox where status = 'Failed') = 0, 'No hand-off failed');
