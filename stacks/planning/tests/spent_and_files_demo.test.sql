-- 0842: spent beside planned from Finance's own figures, only where it can be tied, and files on a plan review.
-- Run: core/tests/run.sh stacks/planning/tests/spent_and_files_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_planning.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql security definer as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.acct(p text) returns uuid language sql security definer as $$ select id from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'account_code' and key = p $$;
create function pg_temp.line(j jsonb, p text) returns jsonb language sql as $$ select x from jsonb_array_elements(j -> 'lines') x where x ->> 'id' = p $$;
-- Money really spent: posted entries on an account
create function pg_temp.spend(p_id text, p_account text, p_fund text, p_amount numeric) returns void language plpgsql security definer as $$ declare on_ date := greatest(fiscal_year_start(fiscal_year()), current_date - 3); begin
  insert into journal_entries (id, entry_date, period, source, description, status) values (p_id, on_, date_trunc('month', on_)::date, 'TEST', 'Test cost', 'Draft');
  insert into journal_lines (entry, account, fund, debit, credit) values (p_id, pg_temp.acct(p_account), p_fund, p_amount, 0), (p_id, control_account('ap', p_fund), p_fund, 0, p_amount);
  update journal_entries set status = 'Posted', posted_at = now() where id = p_id; end $$;

insert into records (kind, key, name, data) values ('account_code', 'PS-T1', 'Title I aides', '{"fasrg": {"fund": "211", "function": "11", "object": "6129", "sub": "00", "org": "101", "pic": "24"}}');
select p.id as plan from pf_plans p where p.kind = 'District' and p.status = 'Approved' limit 1 \gset
select p.id as campus from pf_plans p where p.kind = 'Campus' and p.status = 'Submitted' limit 1 \gset
select s.id as s1 from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where g.plan = :'plan' and exists (select 1 from pf_funding f where f.strategy = s.id and f.account is not null) limit 1 \gset
select s.id as s2 from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where g.plan = :'plan' and s.id <> :'s1' and exists (select 1 from pf_funding f where f.strategy = s.id) limit 1 \gset
-- The approved plan is sealed, so the test's own lines go on it with the seal set aside
set session_replication_role = replica;
delete from pf_funding;
insert into pf_funding (id, org_id, strategy, source, account, grant_ref, fiscal_year, planned) values
  ('fa000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', :'s1', 'General Fund', pg_temp.acct('INSTR'), null, fiscal_year(), 20000),
  ('fa000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', :'s1', 'General Fund', pg_temp.acct('SUP'), null, fiscal_year(), 5000),
  ('fa000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000001', :'s2', 'General Fund', pg_temp.acct('SUP'), null, fiscal_year(), 3000),
  ('fa000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000001', :'s2', 'Local', null, null, fiscal_year(), 1000),
  ('fa000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000001', :'s2', 'A gift', null, 'NO-SUCH-AWARD', fiscal_year(), 400);
set session_replication_role = default;
select pg_temp.spend('PS-1', 'INSTR', '199', 12500), pg_temp.spend('PS-2', 'SUP', '199', 6000);
select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount else 0 end), 0) as sup_held from ledger where account = pg_temp.acct('SUP') and fiscal_year = fiscal_year() \gset
select sum(l.debit - l.credit) as instr from journal_lines l join journal_entries e on e.id = l.entry where l.account = pg_temp.acct('INSTR') and e.status = 'Posted' and e.entry_date >= fiscal_year_start(fiscal_year()) \gset
select sum(l.debit - l.credit) as sup from journal_lines l join journal_entries e on e.id = l.entry where l.account = pg_temp.acct('SUP') and e.status = 'Posted' and e.entry_date >= fiscal_year_start(fiscal_year()) \gset

-- ===== Tied where it can be, and plain where it can't =====
set role authenticated;
select pg_temp.as_('planning_director');
select pf_plan_money(:'plan') as m \gset
select t_ok(t_allowed(:'m'::jsonb) and (:'m'::jsonb ->> 'finance')::boolean, 'Planning and Accountability opens it, and Finance answers in the same moment');
select t_ok(pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000001') ->> 'state' = 'tied' and (pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000001') ->> 'spent')::numeric = :instr, 'An account only one strategy names shows what was spent, from the ledger');
select t_ok(pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000002') ->> 'state' = 'shared' and pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000002') ->> 'spent' is null and pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000002') ->> 'say' like 'Can''t be tied: another planned amount names account SUP too%', 'One two strategies name is not split by guesswork');
select t_ok(pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000004') ->> 'say' = 'Can''t be tied: no account or award is named', 'An amount with no account says so');
select t_ok(pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000005') ->> 'say' like '%Business and Finance has no award named NO-SUCH-AWARD', 'and so does one naming an award Finance does not have');
select t_ok((:'m'::jsonb #>> array['strategies', :'s1', 'spent'])::numeric = :instr and (:'m'::jsonb #>> array['strategies', :'s1', 'untied'])::numeric = 5000 and :'m'::jsonb #>> array['strategies', :'s2', 'spent'] is null, 'A strategy counts only what is tied to it');
select t_ok((:'m'::jsonb ->> 'spent')::numeric = :instr + :sup and (:'m'::jsonb ->> 'planned')::numeric = 29400 and (:'m'::jsonb ->> 'planned_tied')::numeric = 28000 and (:'m'::jsonb ->> 'planned_untied')::numeric = 1400, 'The plan as a whole counts the shared account once');

-- ===== Another plan names the same account =====
reset role;
set session_replication_role = replica;
insert into pf_funding (org_id, strategy, source, account, fiscal_year, planned) select 'a0000000-0000-0000-0000-000000000001', s.id, 'General Fund', pg_temp.acct('INSTR'), fiscal_year(), 700 from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where g.plan = :'campus' limit 1;
set session_replication_role = default;
set role authenticated;
select pg_temp.as_('planning_director');
select pf_plan_money(:'plan') as m \gset
select t_ok(pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000001') ->> 'say' like '%in another plan too%' and (:'m'::jsonb ->> 'spent')::numeric = :sup, 'Then neither plan can claim what was spent on it');
reset role;
select t_ok((select count(*) = 1 from events where name = 'planning.plan_spending.asked'), 'Finance is not asked again within the hour');
update pf_spending set heard_at = now() - interval '2 hours';
select pg_temp.spend('PS-3', 'SUP', '199', 100);
set role authenticated;
select pg_temp.as_('planning_director');
select t_ok((pf_plan_money(:'plan') ->> 'spent')::numeric = :sup + 100, 'After that it is, and the figures are new');

-- ===== An award, and an account whose spending counts on it =====
reset role;
set session_replication_role = replica;
delete from pf_funding;
insert into pf_funding (id, org_id, strategy, source, account, grant_ref, fiscal_year, planned) values
  ('fa000000-0000-0000-0000-000000000011', 'a0000000-0000-0000-0000-000000000001', :'s1', 'Title I, Part A', null, 'TITLE-I-DEMO', fiscal_year(), 9000);
set session_replication_role = default;
select pg_temp.spend('PS-4', 'PS-T1', '211', 4000);
select coalesce(sum(amount), 0) as award from _grant_costs('211') where award = 'TITLE-I-DEMO' and cost_date between fiscal_year_start(fiscal_year()) and fiscal_year_start(fiscal_year() + 1) - 1 \gset
set role authenticated;
select pg_temp.as_('planning_director');
select pf_plan_money(:'plan') as m \gset
select t_ok(:award >= 4000 and (:'m'::jsonb ->> 'spent')::numeric = :award, 'An award shows what Finance counts on it this fiscal year');
reset role;
set session_replication_role = replica;
insert into pf_funding (id, org_id, strategy, source, account, fiscal_year, planned) values ('fa000000-0000-0000-0000-000000000012', 'a0000000-0000-0000-0000-000000000001', :'s2', 'Title I, Part A', pg_temp.acct('PS-T1'), fiscal_year(), 4000);
set session_replication_role = default;
set role authenticated;
select pg_temp.as_('planning_director');
select pf_plan_money(:'plan') as m \gset
select t_ok(pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000011') ->> 'state' = 'shared' and pg_temp.line(:'m', 'fa000000-0000-0000-0000-000000000012') ->> 'state' = 'tied', 'When another strategy names an account on that award, the account is tied and the award is not split');
select t_ok((:'m'::jsonb ->> 'spent')::numeric = :award, 'and the plan does not count the account a second time');

-- ===== The phone says the same, and not everyone sees it =====
select t_ok(planning_app_screen('Plans', jsonb_build_object('plan', :'plan'))::text like '%Planned and spent%' and planning_app_screen('Plans', jsonb_build_object('plan', :'plan'))::text like '%Can''t be tied: another planned amount names%', 'The phone''s plan has the same figures and the same words');
select pg_temp.as_('campus_teacher');
select t_ok(pf_plan(:'plan') is not null and not t_allowed(pf_plan_money(:'plan')) and planning_app_screen('Plans', jsonb_build_object('plan', :'plan'))::text not like '%Planned and spent%', 'A teacher who can read the plan sees what was planned, not what was spent');
select t_ok((select count(*) = 0 from pf_spending), 'nor the figures behind it');
reset role;
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'finance'; delete from pf_spending;
set role authenticated;
select pg_temp.as_('planning_director');
select t_ok(pf_plan_money(:'plan') ->> 'finance' = 'false' and pg_temp.line(pf_plan_money(:'plan'), 'fa000000-0000-0000-0000-000000000011') ->> 'say' like '%has not sent its figures', 'With Business and Finance off, it says so');
reset role;

-- ===== Files on a review =====
select o.id as obj from pf_objectives o join pf_goals g on g.id = o.goal where g.plan = :'plan' and not exists (select 1 from pf_reviews r where r.objective = o.id) limit 1 \gset
select w.id as win from pf_review_windows w join pf_plans p on p.school_year = w.school_year where p.id = :'plan' and w.opens_on <= current_date order by w.opens_on limit 1 \gset
insert into documents (id, title, kind, sha256, storage_path) values ('fd000000-0000-0000-0000-000000000001', 'Benchmark report', 'plan_review_evidence', repeat('a', 64), 'a0000000-0000-0000-0000-000000000001/' || repeat('a', 64) || '.pdf');
set role authenticated;
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(pf_add_review_file(:'obj', :'win', 'fd000000-0000-0000-0000-000000000001')), 'Someone who does not write the review adds no file');
select pg_temp.as_('planning_director');
select pf_add_review_file(:'obj', :'win', 'fd000000-0000-0000-0000-000000000001', 'Benchmark, fall') as f \gset
select t_ok(t_allowed(:'f'::jsonb) and :'f'::jsonb #>> '{files,0,title}' = 'Benchmark, fall', 'A file goes on before a word is written');
select t_ok(not t_allowed(pf_add_review_file(:'obj', :'win', 'fd000000-0000-0000-0000-000000000001')) and not t_allowed(pf_add_review_file(:'obj', :'win', gen_random_uuid())), 'once, and only a file on record');
select t_ok(planning_review_form(:'obj', :'win') #>> '{files,0,title}' = 'Benchmark, fall' and pf_reviews_overview()::text like '%Benchmark, fall%', 'The phone and the website both show it');
select t_ok(t_allowed(pf_remove_review_file((:'f'::jsonb ->> 'id')::uuid)), 'It comes off while the review is open');
select t_ok(planning_review_form(:'obj', :'win') -> 'files' = '[]', 'and is gone from the review');
select pf_add_review_file(:'obj', :'win', 'fd000000-0000-0000-0000-000000000001') ->> 'id' as f2 \gset
select t_ok(t_allowed(pf_save_review(:'obj', :'win', '{"implementation": "Under way", "evidence": "Fall benchmark"}', true)), 'The review is filed');
select t_ok(not t_allowed(pf_remove_review_file(:'f2')) and not t_allowed(pf_add_review_file(:'obj', :'win', 'fd000000-0000-0000-0000-000000000001')) and pf_plan_more(:'plan')::text like '%Benchmark report%', 'and its files stay with it');
select t_ok(not t_allowed(pf_add_review_upload(:'obj', :'win', '{"sha256": "x"}')), 'Nothing is sent to a filed review');
reset role;
