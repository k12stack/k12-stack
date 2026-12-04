-- Wave 1, task 0.3 (0142): the payroll module and its department exist, and finance still owns its own.
-- Run: core/tests/run.sh stacks/payroll/tests/shell.test.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(exists (select 1 from stacks where id = 'payroll'), 'The payroll module is registered');
select t_ok((select app_id from catalog_departments where department_id = 'payroll') = 'business_office',
            'Its department, Payroll, belongs to the Business and Finance Stack');
select t_ok((select stack_id from catalog_departments where department_id = 'payroll') = 'payroll',
            'and binds the payroll module, not finance');
select t_ok(dept_for('payroll') = 'payroll', 'dept_for(''payroll'') names the Payroll department');
select t_ok(dept_for('accounts_payable') = 'accounts_payable', 'Accounts Payable keeps its own department');
