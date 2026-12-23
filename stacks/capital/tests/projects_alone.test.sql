-- Project Management by itself (0512): from the bond to a paid contractor, with no Purchasing and no Finance.
\i stacks/tests/alone.sql
set role authenticated;
select pg_temp.district('projects');

-- ----- The bond, what pays for it, the project and its budget -----
select t_ok(pg_temp.loaded('capital_projects', '[{"program":"Bond 2026","name":"Roof","location_key":"NES","delivery_method":"Design-build"}]') = 'There is no program called "Bond 2026". Add it on Funding, or load Bond programs first.', 'A project with no program says what to load');
select t_ok(pg_temp.no(save_funding_source('PROP-A', 'BOND26', 'Prop A', 'Bond proposition', 100, 'Buildings')) = 'Add the program first, then what pays for it.', 'and so does a funding source');
select t_ok(pg_temp.loaded('capital_programs', '[{"id":"BOND26","name":"Bond 2026","kind":"bond","board_action":"Minutes 2026-02-12, item 8","election_date":"2026-05-02"}]') = 'Committed', 'The bond loads');
select t_ok(pg_temp.loaded('funding_sources', '[{"id":"PROP-A","program":"Bond 2026","name":"Proposition A","authorized":"5000000","purpose":"School buildings"}]') = 'Committed', 'with what voters approved, naming the bond by name');
select t_ok(pg_temp.no(save_capital_program('X', 'X', 'Lottery', 'y')) like 'Kind is Bond,%', 'A wrong kind is explained');
select t_ok(pg_temp.loaded('bond_sales', '[{"series":"2026A","funding_source":"PROP-A","sale_date":"2026-08-20","par_amount":"2000000"}]') = 'Committed', 'and the bonds sold');
select t_ok(pg_temp.loaded('capital_projects', '[{"program":"Bond 2026","name":"Northside roof","location_key":"NES","delivery_method":"Competitive sealed proposals"}]') = 'Committed', 'The project');
select id as pj from capital_projects where name = 'Northside roof' \gset
select t_ok(pg_temp.loaded('cost_codes', '[{"code":"02-150","name":"Roofing","category":"construction"}]') = 'Committed', 'A cost code of its own');
select t_ok(pg_temp.loaded('project_budgets', '[{"project":"Southside roof","cost_code":"02-150","funding_source":"PROP-A","amount":"1","reason":"x"}]') like 'There is no project called "Southside roof"%', 'A budget for an unknown project says so');
select t_ok(pg_temp.loaded('project_budgets', '[{"project":"northside roof","cost_code":"Roofing","funding_source":"Proposition A","amount":"1000000","reason":"Original budget"}]') = 'Committed', 'and names are read as well as numbers');

-- ----- A contract, without Purchasing -----
select t_ok(pg_temp.loaded('construction_contracts', '[{"contract_number":"26-014","project":"Northside roof","vendor":"Bayou Builders","original_amount":"100000","retainage_pct":"5","cost_code":"02-150","funding_source":"PROP-A","starts":"2026-09-01","ends":"2099-08-31"}]') = 'Give the board action that approved the contract.', 'A contract needs the board action behind it');
select t_ok(not exists (select 1 from records where kind in ('vendor', 'contract')), 'and nothing is half saved');
select t_ok(pg_temp.loaded('construction_contracts', '[{"contract_number":"26-014","project":"Northside roof","vendor":"Bayou Builders","original_amount":"100000","retainage_pct":"5","cost_code":"02-150","funding_source":"PROP-A","starts":"2026-09-01","ends":"2099-08-31","board_action":"Minutes 2026-08-13, item 11"}]') = 'Committed', 'With it, the contract is set up');
select id as cc from construction_contracts \gset
select t_ok((select committed = 100000 from project_cost_summary where project = :'pj'), 'and committed against the budget');
select t_ok(pg_temp.no(set_up_contract(:'pj', '26-015', 'Bayou Builders', 'Construction', 5000000, 5, '02-150', 'PROP-A', '2026-09-01', '2099-08-31', 'item 12')) like 'Only $% is uncommitted%', 'never past the budget line');
select t_ok((select count(*) from records where kind = 'contract') = 1, 'and a refused one leaves nothing behind');

-- ----- Schedule of values -----
select t_ok(pg_temp.said('schedule_of_values', '[{"contract_number":"26-014","line_no":"1","description":"Mobilization","value":"10000"},{"contract_number":"26-014","line_no":"2","description":"Shingles","value":"80000"}]') ~ '\$10000.00 left to list|\$10,000.00 left to list', 'The lines load and say what is left');
select t_ok(pg_temp.loaded('schedule_of_values', '[{"contract_number":"26-014","line_no":"3","description":"Too much","value":"20000"}]') like 'The lines so far add up to%', 'They can''t pass the contract');
select pg_temp.in_('mia@smalltown-isd.example');
select id as l1 from sov_lines where line_no = 1 \gset
select t_ok(pg_temp.no(submit_pay_app(:'cc', '2026-11-30', format('[{"sov_line":%s,"this_period":10000}]', :l1)::jsonb)) like 'The schedule of values adds up to $90,000.00 and the contract is $100,000.00. Finish it first.', 'Billing waits until they add up');
select t_ok(pg_temp.loaded('schedule_of_values', '[{"contract_number":"26-014","line_no":"3","description":"Cleanup","value":"10000"}]') = 'Committed', 'The last line');

-- ----- Three people, then a payment from outside -----
select pg_temp.in_('sam@smalltown-isd.example');
select submit_pay_app(:'cc', '2026-11-30', format('[{"sov_line":%s,"this_period":10000}]', :l1)::jsonb) ->> 'id' as pa \gset
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(t_allowed(certify_pay_app(:'pa')), 'One enters, one certifies');
select t_ok(pg_temp.no(record_pay_app_paid(:'pa', 'CK-1')) like '%paid only after it is approved%', 'It is not paid before it is approved');
select pg_temp.in_('gina@smalltown-isd.example');
select pg_temp.hat('Director');
select t_ok(approve_pay_app(:'pa') ->> 'invoice' is null, 'and one approves. No invoice goes to a stack that is off');
reset role;
select t_ok(not exists (select 1 from invoices where org_id = (select id from organizations where slug = 'smalltown-isd')), 'nobody has a hidden invoice');
set role authenticated;
select t_ok((select status = 'Approved' and due_on is not null from pay_apps where id = :'pa'), 'and the day to pay it by is kept');
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(pg_temp.no(record_pay_app_paid(:'pa', 'CK-1')) is not null and pg_temp.no(record_project_spending(:'pj', '02-150', 'PROP-A', 5, current_date, 'x')) is not null, 'A Specialist does not record payments');
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(pg_temp.loaded('pay_app_payments', format('[{"pay_app":"%s","reference":"CK-1","paid_on":"2026-12-15","amount":"9000"}]', :'pa')::jsonb) like '%is for $9,500.00 and the payment is $9,000.00%', 'A different amount is stopped');
select t_ok(pg_temp.said('pay_app_payments', format('[{"pay_app":"%s","reference":"CK-1","paid_on":"2026-12-15","amount":"9500"}]', :'pa')::jsonb) = :'pa' || ' is paid', 'The file from finance marks it paid');
select t_ok(pg_temp.said('pay_app_payments', format('[{"pay_app":"%s","reference":"CK-1"}]', :'pa')::jsonb) ~ 'already marked paid', 'and the same file again changes nothing');
select t_ok((select spent = 9500 from project_cost_summary where project = :'pj') and (select paid_to_date = 9500 from construction_contract_status where id = :'cc'), 'Spent and paid to date follow');
select t_ok(pg_temp.said('project_spending', '[{"project":"Northside roof","cost_code":"Roofing","funding_source":"PROP-A","amount":"250.75","paid_on":"2026-12-01","reference":"V-9"},{"project":"Northside roof","cost_code":"Roofing","funding_source":"PROP-A","amount":"250.75","paid_on":"2026-12-01","reference":"V-9"}]') ~ 'already on file', 'Other spending counts once by its reference');
select t_ok((select spent = 9750.75 from project_cost_summary where project = :'pj'), 'and shows');

-- ----- With Finance on, only Finance marks it paid -----
reset role;
insert into org_stacks (org_id, stack_id) select id, 'finance' from organizations where slug = 'smalltown-isd';
set role authenticated;
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(pg_temp.no(record_project_spending(:'pj', '02-150', 'PROP-A', 5, current_date, 'x')) like 'Business and Finance posts spending here by itself%', 'Turning Finance on takes this back');
