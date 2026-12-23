-- Sign up: sign in with Google, accept the terms, create an organization, pick stacks, and work in it with two hats.
\set A    'a0000000-0000-0000-0000-000000000001'
insert into auth.users (id, email, is_anonymous) values
  ('10000000-0000-0000-0000-00000000000a', 'gina@smalltown-isd.example', false),
  ('10000000-0000-0000-0000-00000000000b', 'omar@other-isd.example', false),
  ('10000000-0000-0000-0000-00000000000c', null, true);
select count(*) as a_wos from work_orders where org_id = :'A' \gset
-- Every stack in the catalog is live since the Transportation Stack opened (0238), so this test brings a coming-soon one of its own.
insert into stack_catalog (app_id, name, default_chief, status, sort) values ('not_built_yet', 'A stack that is not built yet', 'coo', 'coming_soon', 990);
set role authenticated;

-- ===== Who may create one =====
select set_config('request.jwt.claims', '{"sub":"10000000-0000-0000-0000-00000000000c","is_anonymous":true}', false);
select t_ok(not t_allowed(create_organization('Demo Hack ISD', '{work_orders}', true)), 'A demo visitor can''t create an organization');
select set_config('request.jwt.claims', '{"sub":"10000000-0000-0000-0000-00000000000a","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"gina@smalltown-isd.example","user_metadata":{"full_name":"Gina Ortiz"}}', false);
select t_ok(not t_allowed(create_organization('Smalltown ISD', '{work_orders}', false)), 'The terms must be accepted');
select t_ok(not t_allowed(create_organization('Smalltown ISD', '{flight_school}', true)), 'Only real stacks can be picked');
select t_ok(not t_allowed(create_organization('Smalltown ISD', '{not_built_yet}', true)), 'Coming-soon stacks can''t be picked yet');
select t_ok(not t_allowed(create_organization('Smalltown ISD', '{purchasing}', true)), 'Purchasing is part of the Business and Finance Stack now');

-- ===== Gina creates Smalltown ISD with Work Orders and Business and Finance =====
select create_organization('Smalltown ISD', '{work_orders,business_office}', true) as made \gset
select t_ok((:'made'::jsonb ->> 'allowed')::boolean and :'made'::jsonb ->> 'slug' ~ '^smalltown-isd-[0-9a-f]{4}$', 'Gina creates Smalltown ISD');
select :'made'::jsonb ->> 'org' as gina_org \gset
select t_ok(current_org() = :'gina_org', 'She is working in it');
select name_cfo('Fay Chief', 'cfo@smalltown-isd.example');
select t_ok(whoami() -> 'org' ->> 'name' = 'Smalltown ISD' and whoami() -> 'apps' = '["work_orders", "business_office"]'::jsonb, 'Its stacks are the ones she picked');
select t_ok(jsonb_array_length(whoami() -> 'hats') = 2 and whoami() -> 'person' ->> 'title' = 'System Architect'
            and whoami() -> 'person' ->> 'name' = 'Gina Ortiz', 'She starts as the System Architect, with a second hat');
select t_ok((select value #>> '{}' from settings where key = 'district_name') = 'Smalltown ISD'
            and (select value #>> '{}' from settings where key = 'demo_mode') = 'false', 'The district''s name is set and demo logins are off');
select t_ok((select count(*) from roles) >= 5 and exists (select 1 from authority_rules), 'It starts with job titles and approval rules');
select t_ok((select count(*) from work_orders) = 0 and (select count(*) from people) = 3, 'It starts empty: none of the other districts'' records');
select t_ok((select count(*) from org_units where kind = 'department') = 4
            and (select count(*) from role_assignments where role = 'Director') = 4, 'Each stack has its departments (Business and Finance: Purchasing, Accounts Payable, Payroll), run by her Director hat');
select t_ok((select array_agg(id order by id) from org_units where kind = 'chief') = '{cao,cco,cfo,chro,coo,cos,cto}'
            and not exists (select 1 from org_units where kind = 'chief' and reports_to <> 'supt'),
            'All seven chief offices report to the Superintendent');
select t_ok((select reports_to from org_units where id = 'maintenance') = 'coo'
            and (select reports_to from org_units where id = 'purchasing') = 'cfo'
            and (select reports_to from org_units where id = 'accounts_payable') = 'cfo',
            'Each department sits under its stack''s chief: Maintenance under the COO, Purchasing and AP under the CFO');

-- The Architect hat sets up; the Director hat works
select t_ok(t_allowed(switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = 'Director'))),
            'She switches to her Director hat');
select t_ok(whoami() -> 'person' ->> 'title' = 'Director' and current_org() = :'gina_org', 'Now she is the Director');
select t_ok(t_allowed(create_work_order('Gym lights out', 'Half the gym is dark', null, null, 'High', 'Coach', 'Web form', null, 'Electrical')),
            'As Director she submits a work order');
select t_ok((select count(*) from work_orders) = 1, 'It is in Smalltown ISD');
select t_ok(not t_allowed(switch_hat('00000000-0000-0000-0000-000000000001')), 'She can''t wear someone else''s hat');
select t_ok(t_allowed(switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = 'System Architect'))),
            'She switches back to the System Architect (0107)');
select t_ok(whoami() -> 'person' ->> 'title' = 'System Architect', 'and is the System Architect again');
select t_ok(t_allowed(switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = 'Director'))),
            'and to the Director again');

-- Adding a stack later
select t_ok(not t_allowed(add_stacks('{not_built_yet}')), 'A coming-soon stack can''t be added yet');
select t_ok(t_allowed(add_stacks('{projects}')), 'The owner adds the Project Management Stack later');
select t_ok(whoami() -> 'apps' ? 'projects', 'It shows up in her stacks');
select t_ok(exists (select 1 from org_units where id = 'construction')
            and exists (select 1 from role_assignments where department_id = 'construction' and role = 'Director'), 'Its department comes with it, run by her Director hat');

-- ===== Other districts can't see Smalltown ISD, and it can't see them =====
select set_config('request.jwt.claims', '{"sub":"10000000-0000-0000-0000-00000000000b","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"omar@other-isd.example"}', false);
select t_ok(current_org() is null and (select count(*) from work_orders) = 0 and (select count(*) from people) = 0,
            'Another signed-in person sees nothing until they create or join an organization');
select t_ok(not t_allowed(choose_organization(:'gina_org')), 'and can''t switch into hers');
select t_ok(my_organizations() = '[]'::jsonb, 'Their organization list is empty');
reset role;
select t_ok((select count(*) from work_orders where org_id = :'A') = :a_wos, 'The other district is untouched');
select t_ok(exists (select 1 from inspection_templates where org_id = :'gina_org'), 'Smalltown ISD starts with inspection checklists');
set role authenticated;

-- ===== Limits =====
select set_config('request.jwt.claims', '{"sub":"10000000-0000-0000-0000-00000000000a","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"gina@smalltown-isd.example"}', false);
select t_ok(jsonb_array_length(my_organizations()) = 1 and my_organizations() -> 0 ->> 'name' = 'Smalltown ISD', 'Gina''s organization list');
select t_ok(t_allowed(create_organization('Smalltown ISD', '{}', true)) and t_allowed(create_organization('Third ISD', '{}', true)),
            'She can create more (a repeated name gets its own address)');
select t_ok(not t_allowed(create_organization('Fourth ISD', '{}', true)), 'Up to 3 organizations each in the pilot');
reset role;
select t_ok((select count(distinct slug) from organizations where created_by = '10000000-0000-0000-0000-00000000000a') = 3, 'Each has its own address');
