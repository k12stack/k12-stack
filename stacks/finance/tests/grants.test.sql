-- BF-25 Grants (0137). V-12 is not supplied: the record, budget to actual and the reimbursement worksheet only.
-- Run: core/tests/run.sh stacks/finance/tests/grants.test.sql
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('211-11-6399.00-101', 'Title I supplies', '211', '11', '6399', '101', '11', '00')), 'A Title I supplies account');
select t_ok(t_allowed(save_account_code('211-11-6119.00-101', 'Title I teacher pay', '211', '11', '6119', '101', '11', '00')), 'and a Title I payroll account');
select t_ok(t_allowed(save_account_code('211-00-2110.00-999', 'Title I payables', '211', '00', '2110', '999', '99', '00')), 'and its payables');

-- ===== The award =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_grant('T1-2027', 'Title I, Part A', '211', 'Federal through the state', current_date - 60, current_date + 300, 500000)), 'A clerk cannot set up a grant');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((save_grant('T1-2027', 'Title I, Part A', '211', 'Federal through the state', current_date - 60, current_date + 300, 500000,
  p_budget => '{"6119": 400000, "6399": 150000}') ->> 'reason') like 'The budget lines add to%', 'A budget larger than the award is refused');
select t_ok(t_allowed(save_grant('T1-2027', 'Title I, Part A', '211', 'Federal through the state', current_date - 60, current_date + 300, 500000,
  'U.S. Department of Education through TEA', '84.010A', '27610101079001', current_date - 70, 0.0412, 'As stated in the notice of grant award',
  'Supplement, not supplant; time and effort on file', '{"6119": 400000, "6399": 100000}')), 'The award is recorded with its budget by object');

-- ===== Budget to actual ties to the journal for the grant's fund =====
reset role;
insert into journal_entries (id, entry_date, period, source, description, status, posted_at)
  values ('JE-G1', current_date, date_trunc('month', current_date)::date, 'TEST', 'Title I supplies', 'Draft', null),
         ('JE-G2', current_date, date_trunc('month', current_date)::date, 'TEST', 'Title I pay', 'Draft', null);
insert into journal_lines (entry, account, fund, debit, credit) values
  ('JE-G1', t_rec('account_code', '211-11-6399.00-101'), '211', 1250, 0), ('JE-G1', t_rec('account_code', '211-00-2110.00-999'), '211', 0, 1250),
  ('JE-G2', t_rec('account_code', '211-11-6119.00-101'), '211', 30000, 0), ('JE-G2', t_rec('account_code', '211-00-2110.00-999'), '211', 0, 30000);
update journal_entries set status = 'Posted', posted_at = now() where id in ('JE-G1', 'JE-G2');
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select actual from grant_budget_to_actual('T1-2027') where object = '6399') = 1250 and (select remaining from grant_budget_to_actual('T1-2027') where object = '6399') = 98750,
  'Supplies: budget, actual and what is left');
reset role;
select t_ok((select sum(actual) from grant_budget_to_actual('T1-2027')) =
            (select sum(jl.debit - jl.credit) from journal_lines jl join journal_entries je on je.id = jl.entry join records r on r.id = jl.account
              where je.status = 'Posted' and jl.fund = '211' and left(r.data -> 'fasrg' ->> 'object', 1) = '6'), 'Budget to actual ties to the journal for the grant''s fund');
set role authenticated;

-- ===== The reimbursement worksheet =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((grant_reimbursement('T1-2027') ->> 'request_now')::numeric = 31250, 'The worksheet: $31,250 spent and nothing requested yet');
select t_ok(grant_reimbursement('T1-2027') ->> 'note' like '%Indirect cost is not in these figures.%', 'and it says indirect cost is not in it (0783)');
select t_ok(not t_allowed(request_grant_draw('T1-2027', current_date, 40000)), 'A request larger than the worksheet supports is refused');
select request_grant_draw('T1-2027', current_date, 31250) ->> 'id' as gd \gset
select t_ok((grant_reimbursement('T1-2027') ->> 'request_now')::numeric = 0, 'Once requested, nothing more is due');
select t_ok(t_allowed(record_grant_draw_received(:'gd', current_date)), 'and the money''s arrival is recorded');

-- ===== A purchase on a grant fund shows the threshold in force =====
reset role;
update settings set value = '10000' where key = 'federal_micro_purchase';
update settings set value = '50000' where key = 'federal_micro_purchase_local';
set role authenticated;
select purchase_thresholds_for(t_rec('account_code', '211-11-6399.00-101')) as th \gset
select t_ok((:'th'::jsonb ->> 'grant') = 'T1-2027' and (:'th'::jsonb -> 'micro_purchase' ->> 'amount')::numeric = 10000,
  'A requisition on a grant fund shows the federal threshold in force, the lower one while the gates are unmet');
select t_ok(not (purchase_thresholds_for(t_rec('account_code', 'SUP')) ->> 'federal')::boolean, 'A local account shows no federal threshold');
reset role;
