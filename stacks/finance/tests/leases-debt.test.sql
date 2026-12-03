-- BF-27 Leases and subscriptions (schedule only) and BF-28 Debt service (0139).
-- Run: core/tests/run.sh stacks/finance/tests/leases-debt.test.sql
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;

-- ===== BF-27: the schedule, and nothing more =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_lease('COPIERS', 'Lease', 'Copiers, district-wide', 'V-GCPAPER', 'SUP', '2026-07-01', '2029-06-30', 4200, 'Monthly')), 'A clerk cannot record a lease');
select set_config('request.jwt.claim.sub', :'RAY', false);
select save_lease('COPIERS', 'Lease', 'Copiers, district-wide', 'V-GCPAPER', 'SUP', '2026-07-01', '2029-06-30', 4200, 'Monthly') as l \gset
select t_ok(t_allowed(:'l'::jsonb) and (:'l'::jsonb ->> 'label') like 'LEGAL REVIEW REQUIRED%', 'A lease is recorded, labelled LEGAL REVIEW REQUIRED');
select t_ok((select count(*) from lease_schedule('COPIERS')) = 36 and (select sum(payment) from lease_schedule('COPIERS')) = 151200, 'Its schedule: 36 monthly payments, $151,200');
select t_ok(t_allowed(save_lease('LMS-SUB', 'Subscription', 'Learning platform', 'V-GCPAPER', 'SUP', '2026-08-01', '2028-07-31', 30000, 'Annually')), 'A subscription is recorded');
select t_ok((select count(*) from lease_schedule('LMS-SUB')) = 2, 'with its two annual payments');
reset role;
select t_ok(not exists (select 1 from journal_entries where source in ('COPIERS', 'LMS-SUB')), 'No amortization or liability entry is posted');
set role authenticated;

-- ===== BF-28: a bond sale in Project Management opens a debt issue =====
reset role;
select _publish('capital.bonds.sold', jsonb_build_object('series', 'Series 2026', 'par', 100000, 'sale_date', '2026-09-01', 'funding_source', '2025 bond'), null);
select t_ok((select par from debt_issues where id = 'Series 2026') = 100000 and (select source from debt_issues where id = 'Series 2026') = 'project_management',
  'Finance hears the bond sale and opens a debt issue');
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('599-71-6511.00-999', 'Bond principal', '599', '71', '6511', '999', '99', '00')), 'Debt service principal');
select t_ok(t_allowed(save_account_code('599-71-6521.00-999', 'Bond interest', '599', '71', '6521', '999', '99', '00')), 'and interest');
select t_ok(t_allowed(save_account_code('599-00-1110.00-999', 'Debt service cash', '599', '00', '1110', '999', '99', '00')), 'and cash');
select t_ok(not t_allowed(save_debt_issue('Series 2026', null, 100000, '2026-09-01', '599', 'SUP', '599-71-6521.00-999')), 'The accounts must be in the debt service fund');
select t_ok(t_allowed(save_debt_issue('Series 2026', null, 100000, '2026-09-01', '599', '599-71-6511.00-999', '599-71-6521.00-999')), 'The district picks its debt service fund and accounts');
select t_ok(not t_allowed(save_debt_schedule('Series 2026', '[{"due_on": "2027-02-15", "principal": 0, "interest": 2500}]')), 'A schedule whose principal is not the par is refused');
select t_ok(t_allowed(save_debt_schedule('Series 2026', ('[{"due_on": "' || (current_date - 10) || '", "principal": 0, "interest": 2500},
  {"due_on": "2027-08-15", "principal": 50000, "interest": 2500}, {"due_on": "2028-08-15", "principal": 50000, "interest": 1250}]')::jsonb)), 'The schedule is saved');
select t_ok(not t_allowed(pay_debt_service('Series 2026', current_date - 10)), 'A specialist cannot pay debt service');
reset role;
update role_assignments set role = 'Manager' where person_id = :'RAY' and department_id = dept_for('accounts_payable');
set role authenticated;
select t_ok((pay_debt_service('Series 2026', current_date - 10) ->> 'reason') ilike '%own%', 'Whoever set up the issue does not pay it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(pay_debt_service('Series 2026', current_date - 10, current_date - 9)), 'Another manager pays the interest due');
select t_ok(not t_allowed(pay_debt_service('Series 2026', current_date - 10)), 'once');
reset role;
select t_ok((select sum(l.debit) from journal_lines l join journal_entries e on e.id = l.entry where e.source like 'Series 2026-%' and e.status = 'Posted')
          = (select sum(principal + interest) from debt_schedule where issue = 'Series 2026' and paid_on is not null)
        and not exists (select 1 from journal_lines l join journal_entries e on e.id = l.entry where e.source like 'Series 2026-%' and l.fund <> '599'),
  'Scheduled payments tie to the journal, in the debt service fund');
select t_ok((select outstanding from outstanding_debt() where issue = 'Series 2026') = 100000 and (select next_due from outstanding_debt() where issue = 'Series 2026') = '2027-08-15',
  'The outstanding debt report: all principal still owed, next payment August 2027');

-- With Project Management off, a debt issue is entered by hand.
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(save_debt_issue('Note 2025', 'Equipment note', 600000, '2025-06-01', '599', '599-71-6511.00-999', '599-71-6521.00-999')), 'A debt issue is entered by hand');
reset role;
