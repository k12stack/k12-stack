-- BF-08 (second part) Recurring journal entries (0112).
-- Run: core/tests/run.sh stacks/finance/tests/recurring-entries.test.sql
--
-- Ana: Accounts Payable, Clerk. Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist.
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select (date_trunc('month', current_date) - interval '1 month')::date as lastm \gset
select date_trunc('month', current_date)::date as thism \gset
set role authenticated;

-- ===== Saving a template =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_journal_template('Monthly copier lease', 'Reclassify the lease', 31,
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 400), jsonb_build_object('account', 'LEGAL', 'credit', 400)))),
  'A clerk cannot save a recurring entry');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(save_journal_template('Bad account', null, 1,
  jsonb_build_array(jsonb_build_object('account', 'NOPE', 'debit', 1), jsonb_build_object('account', 'LEGAL', 'credit', 1)))),
  'A template naming an account that does not exist is refused');
select t_ok(not t_allowed(save_journal_template('Bad day', null, 0,
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 1), jsonb_build_object('account', 'LEGAL', 'credit', 1)))),
  'and so is a day of the month outside 1 to 31');
select save_journal_template('Monthly copier lease', 'Reclassify the lease', 31,
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 400), jsonb_build_object('account', 'LEGAL', 'credit', 400))) as t1 \gset
select t_ok(t_allowed(:'t1'::jsonb) and ((:'t1'::jsonb) ->> 'balanced')::boolean, 'A Specialist saves a recurring entry, and it balances');
select (:'t1'::jsonb) ->> 'id' as tpl \gset
select t_ok((save_journal_template('Monthly copier lease', 'Reclassify the lease, corrected', 31,
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 450), jsonb_build_object('account', 'LEGAL', 'credit', 450)))) ->> 'id' = :'tpl'
  and (select count(*) from journal_templates) = 1, 'Saving under the same name changes the template rather than adding another');

-- ===== The month knows one is owed =====
select t_ok((period_checklist(:'lastm'::date) ->> 'recurring_not_posted')::int = 1, 'The checklist counts a recurring entry not yet posted for the month');
select t_ok((select count(*) from period_blockers(:'lastm'::date)) = 0, 'It does not stop the close unless the district puts it on its list');
reset role;
update settings set value = value || '["recurring_not_posted"]' where key = 'month_close_blockers';
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select sentence from period_blockers(:'lastm'::date) where key = 'recurring_not_posted') like '%Monthly copier lease%',
  'On the list, it stops the close and the sentence names it');

-- ===== Drafting =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(draft_recurring_entries(:'lastm'::date)), 'A clerk cannot draft the month''s recurring entries');
select set_config('request.jwt.claim.sub', :'RAY', false);
select draft_recurring_entries(:'lastm'::date) as d1 \gset
select t_ok(t_allowed(:'d1'::jsonb) and ((:'d1'::jsonb) ->> 'drafted')::int = 1, 'A Specialist drafts them: one entry');
select (:'d1'::jsonb) -> 'entries' ->> 0 as je \gset
select t_ok((select status from journal_entries where id = :'je') = 'Draft', 'It is a draft: nothing is posted by drafting');
select t_ok((select entry_date from journal_entries where id = :'je') = (:'thism'::date - 1),
  'Day 31 in a shorter month lands on the month''s last day');
select t_ok((select source from journal_entries where id = :'je') = :'tpl' and (select sum(debit) from journal_lines where entry = :'je') = 450,
  'It carries the template''s lines and points back at the template');
select t_ok(((draft_recurring_entries(:'lastm'::date)) ->> 'drafted')::int = 0 and (select count(*) from journal_entries where source = :'tpl') = 1,
  'Drafting the same month again adds nothing');
select t_ok((period_checklist(:'lastm'::date) ->> 'recurring_not_posted')::int = 1, 'A draft is not posted, so the month still shows it as owed');
select t_ok(not t_allowed(post_journal_entry(:'je')), 'Whoever drafted it cannot post it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'je')), 'A Manager who did not draft it posts it');
select t_ok((period_checklist(:'lastm'::date) ->> 'recurring_not_posted')::int = 0, 'and the month no longer shows it as owed');
select t_ok((period_checklist(:'thism'::date) ->> 'recurring_not_posted')::int = 1, 'This month still owes its own');

-- ===== Switched off, and bulk load =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(set_journal_template_active(:'tpl', false)), 'A Specialist switches a template off');
select t_ok((period_checklist(:'thism'::date) ->> 'recurring_not_posted')::int = 0, 'Switched off, it is not owed');
select t_ok(((draft_recurring_entries(:'thism'::date)) ->> 'drafted')::int = 0, 'Drafting skips it');
select t_ok(t_allowed(add_journal_template_line('Quarterly transfer', 15, 'Loaded from a file', 'SUP', 100, null, 'first line')), 'A line loaded from a file starts a template');
select t_ok(not ((add_journal_template_line('Quarterly transfer', 15, null, 'LEGAL', null, 60, 'second line')) ->> 'balanced')::boolean,
  'A template that does not balance yet says so');
select t_ok(((add_journal_template_line('Quarterly transfer', 15, null, 'LEGAL', null, 40, 'third line')) ->> 'balanced')::boolean,
  'and balances once its lines are all in');
select t_ok((select jsonb_array_length(lines) from journal_templates where name = 'Quarterly transfer') = 3, 'Three rows made one template with three lines');
select t_ok(exists (select 1 from import_kinds where kind = 'journal_templates'), 'Recurring entries are a bulk import kind');

-- ===== The wall =====
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000011', false);
select t_ok((select count(*) from journal_templates) = 0, 'Someone outside finance sees no templates');
reset role;
