-- BF-18 Budget adoption (0129). Law: Tex. Educ. Code ch. 44 (TEC-44/SOURCE.md).
-- Run: core/tests/run.sh stacks/finance/tests/budget-adoption.test.sql
--
-- Ana: Accounts Payable, Clerk. Tess: Manager. The CFO is the chief over Accounts Payable.
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select fiscal_year() as fy \gset
select (current_date - 5) as meet, (current_date - 20) as ran, (current_date - 40) as early \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select start_budget(:fy + 1, 'adopted') ->> 'id' as work \gset
select t_ok(:'work' like 'BV-%', 'Finance has a working budget for next year');

-- ===== Step 1: the proposed budget =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(propose_budget(:'work')), 'A clerk cannot propose the budget');
select set_config('request.jwt.claim.sub', :'TESS', false);
select propose_budget(:'work') ->> 'id' as prop \gset
select t_ok(:'prop' like 'BV-%' and :'prop' <> :'work', 'The working version becomes a new proposed version');
select t_ok((select status from budget_versions where id = :'work') = 'Locked', 'and the working version is locked');
select t_ok((select sum(amount) from budget_version_lines where version = :'prop') = (select sum(amount) from budget_version_lines where version = :'work'),
  'with every line carried over');
select t_ok(not t_allowed(propose_budget(:'work')), 'There is one proposed budget a year');
select t_ok((select bool_and(done) from budget_adoption_steps(:'prop') where step = 1) and (select count(*) from budget_adoption_steps(:'prop')) = 7,
  'The checklist has seven steps, and the first is done');
select t_ok((select note from budget_adoption_steps(:'prop') where step = 1) like '%UNVERIFIED — LEGAL REVIEW REQUIRED%',
  'The SBOE date it does not know is labelled unverified');

-- ===== A locked version cannot change, even by direct write =====
reset role;
do $$ begin
  update budget_version_lines set amount = amount + 1 where version = (select id from budget_versions where kind = 'Working' and status = 'Locked' limit 1);
  raise exception 'no error';
exception when check_violation then null; end $$;
set role authenticated;
select t_ok(true, 'Changing a locked version''s lines is refused at the database');

-- ===== Steps 2 to 4: the notice =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(adopt_budget(:'prop', :'meet'::date, 'MIN item 9')), 'Nothing is adopted before the notice is recorded');
select record_budget_notice(:'prop', (:'meet'::date + time '18:00') at time zone 'America/Chicago', 'Board room, 100 Main St.',
  :'early'::date, 'The Daily Ledger', :'early'::date, 'https://district.example/budget') as n1 \gset
select t_ok(t_allowed(:'n1'::jsonb) and jsonb_array_length(:'n1'::jsonb -> 'warnings') = 1, 'A notice 35 days early is recorded, with a warning');
select t_ok((select problem from budget_adoption_steps(:'prop') where step = 2) like '35 days%' and not (select done from budget_adoption_steps(:'prop') where step = 2),
  'and the checklist shows the notice does not meet § 44.004(b)');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((adopt_budget(:'prop', :'meet'::date, 'MIN item 9') ->> 'reason') like '%44.004(b)%', 'Adoption is refused: the notice ran too early');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(record_budget_notice(:'prop', (:'meet'::date + time '18:00') at time zone 'America/Chicago', 'Board room, 100 Main St.',
  :'ran'::date, 'The Daily Ledger', :'ran'::date, 'https://district.example/budget')), 'The notice is published again, 15 days before');
select t_ok((select done from budget_adoption_steps(:'prop') where step = 2) and (select done from budget_adoption_steps(:'prop') where step = 3),
  'Notice and summary are done');

-- ===== Step 5: adoption =====
select t_ok(not t_allowed(adopt_budget(:'prop', :'meet'::date, 'MIN item 9')), 'A manager cannot record the adoption');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((adopt_budget(:'prop', :'meet'::date - 1, 'MIN item 9') ->> 'reason') like '%before the meeting%', 'Not before the meeting');
select t_ok(not t_allowed(adopt_budget(:'prop', :'meet'::date, '  ')), 'An adoption needs the board action');
select t_ok((adopt_budget(:'prop', current_date + 1, 'MIN item 9') ->> 'reason') like '%future%', 'and is recorded after the vote, not before');

-- The tax rate went first without the § 44.004(j) election: refused.
reset role;
update budget_adoptions set tax_rate_adopted_on = :'meet'::date - 1 where version = :'prop';
set role authenticated;
select t_ok((adopt_budget(:'prop', :'meet'::date, 'MIN item 9') ->> 'reason') like '%44.004(g)%', 'The budget comes before the tax rate');
reset role;
update budget_adoptions set tax_rate_adopted_on = null where version = :'prop';
set role authenticated;

select adopt_budget(:'prop', :'meet'::date, 'MIN item 9') as ad \gset
select t_ok(t_allowed(:'ad'::jsonb), 'The board''s adoption is recorded');
select t_ok((select kind || ' ' || status from budget_versions where id = :'prop') = 'Adopted Locked', 'The version is adopted and locked');
select t_ok((select sum(amount) from budget_lines where fiscal_year = :fy + 1) = (select sum(amount) from budget_version_lines where version = :'prop')
        and (select count(*) from budget_lines where fiscal_year = :fy + 1) = (select count(*) from budget_version_lines where version = :'prop'),
  'Its lines become the adopted budget for the year');
select t_ok((:'ad'::jsonb ->> 'keep_posted_until')::date = (:'meet'::date + interval '3 years')::date, 'It stays posted until the third anniversary (§ 44.0051)');

-- ===== The archived document =====
select t_ok((select encode(sha256(convert_to(document_text, 'UTF8')), 'hex') from budget_adoptions where version = :'prop') = :'ad'::jsonb ->> 'sha256',
  'The archived document hashes to the recorded value');
select t_ok((select d.sha256 from documents d where d.id = (:'ad'::jsonb ->> 'document')::uuid) = :'ad'::jsonb ->> 'sha256'
        and exists (select 1 from approval_documents where record_kind = 'budget_version' and record_id = :'prop' and step = 'adopted' and sha256 = :'ad'::jsonb ->> 'sha256'),
  'It is filed once and sealed with the adoption');
select t_ok((check_document((:'ad'::jsonb ->> 'document')::uuid, :'ad'::jsonb ->> 'sha256') ->> 'same')::boolean, 'Checking it again finds it unchanged');
select t_ok((select document_text from budget_adoptions where version = :'prop') like '%Board action: MIN item 9%', 'The document names the board action');
select t_ok(exists (select 1 from events where name = 'finance.budget.adopted' and payload ->> 'version' = :'prop'), 'Adoption is announced');

-- ===== An adopted version cannot be edited =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(save_budget_request(:'prop', 'LEGAL', 1, 'Late change')), 'An adopted version takes no more requests');
reset role;
do $$ begin
  update budget_version_lines set amount = 0 where version = (select id from budget_versions where kind = 'Adopted' limit 1);
  raise exception 'no error';
exception when check_violation then null; end $$;
do $$ begin
  update budget_versions set status = 'Open' where kind = 'Adopted';
  raise exception 'no error';
exception when check_violation then null; end $$;
do $$ begin
  update budget_versions set kind = 'Working' where kind = 'Adopted';
  raise exception 'no error';
exception when check_violation then null; end $$;
set role authenticated;
select t_ok(true, 'The adopted version''s lines, status and kind cannot be changed, even directly');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(adopt_budget(:'prop', :'meet'::date, 'MIN item 9')), 'It cannot be adopted twice');

-- ===== Steps 6 and 7 =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(record_adopted_budget_step(:'prop', 'posted', :'meet'::date - 1, 'https://district.example/adopted')), 'Not posted before it was adopted');
select t_ok(t_allowed(record_adopted_budget_step(:'prop', 'posted', :'meet'::date, 'https://district.example/adopted')), 'Posted on the website');
select t_ok(t_allowed(record_adopted_budget_step(:'prop', 'filed', :'meet'::date + 2)), 'Filed with TEA');
select t_ok((select count(*) from budget_adoption_steps(:'prop') where done) = 7, 'Every step is done');

-- ===== BF-19: an amendment to the adopted year keeps a locked Amended version (0130) =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select (select r.key from budget_lines b join records r on r.id = b.account where b.fiscal_year = :fy + 1 order by b.amount desc limit 1) as big \gset
select prepare_budget_amendment(:fy + 1, 'Amendment', 'Fuel costs rose', false, jsonb_build_array(jsonb_build_object('account', :'big', 'change', 100))) ->> 'id' as am \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select record_budget_amendment(:'am') ->> 'version' as amv \gset
select t_ok((select kind || ' ' || status || ' ' || source from budget_versions where id = :'amv') = 'Amended Locked ' || :'prop',
  'Amending the adopted year keeps a locked Amended version from the adopted one');
select t_ok((select sum(amount) from budget_version_lines where version = :'amv') = (select sum(amount) from budget_version_lines where version = :'prop') + 100,
  'holding the whole budget after the change');
select t_ok((select count(*) from budget_adoption_steps(:'prop') where done) = 7, 'The adoption record is unchanged');
reset role;
