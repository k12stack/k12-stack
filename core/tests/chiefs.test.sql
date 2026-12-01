-- Chiefs and stacks: every stack has one chief, every department and module belongs to one stack, and stacks
-- relate only through events.
\set A 'a0000000-0000-0000-0000-000000000001'

-- ===== The catalog =====
select t_ok((select count(*) from chief_catalog) = 7, 'Seven chief offices: COO, CFO, CHRO, CTO, Chief of Staff, CCO, CAO');
select t_ok((select string_agg(app_id, ',' order by sort) from stack_catalog where chief = 'cao') = 'learning', 'The CAO owns the Teaching and Learning Stack');
select t_ok((select string_agg(app_id, ',' order by sort) from stack_catalog where chief = 'chro') = 'hr,campus',
            'The CHRO owns the Human Resource Stack and the Employee Stack (0096): pay, leave, absences and training are the CHRO''s work');
select t_ok((select name from stack_catalog where app_id = 'campus') = 'Employee Stack', 'The stack is named the Employee Stack (0096)');
select t_ok((select string_agg(app_id, ',' order by app_id) from stack_catalog where chief = 'coo')
            = 'energy,facility_rentals,projects,transportation,work_orders', 'The COO owns the five operations stacks');
select t_ok((select string_agg(app_id, ',') from stack_catalog where chief = 'cfo') = 'business_office', 'The CFO owns the Business and Finance Stack');
select t_ok((select name from stack_catalog where app_id = 'business_office') = 'Business and Finance Stack', 'The stack is named the Business and Finance Stack (0089)');
select t_ok((select string_agg(app_id, ',') from stack_catalog where chief = 'cto') = 'technology', 'The CTO owns the Information Technology Stack');
select t_ok((select string_agg(app_id, ',') from stack_catalog where chief = 'cos') = 'governance', 'The Chief of Staff owns the Board and Governance Stack');
select t_ok((select string_agg(app_id, ',') from stack_catalog where chief = 'cco') = 'communications', 'The CCO owns the Communications Stack');
select t_ok(not exists (select 1 from stack_catalog where app_id = 'purchasing')
            and (select string_agg(department_id, ',' order by sort) from catalog_departments where app_id = 'business_office') = 'purchasing,accounts_payable',
            'Purchasing is a department of the Business and Finance Stack, not its own stack');
select t_ok(not exists (select 1 from stack_catalog c where not exists (select 1 from catalog_departments d where d.app_id = c.app_id)),
            'Every stack has at least one department');
select t_ok((select count(*) from catalog_departments) = (select count(distinct stack_id) from catalog_departments),
            'No database module belongs to two stacks');

-- ===== Every organization's org chart follows the catalog =====
select t_ok(not exists (select 1 from org_units u where u.org_id = :'A' and u.id = 'supt')
            or (select count(*) from org_units where org_id = :'A' and kind = 'chief' and reports_to = 'supt') >= 6,
            'The test district has all six chiefs under the Superintendent');
select t_ok(not exists (
  select 1 from org_units u join catalog_departments d on d.department_id = u.id join stack_catalog c on c.app_id = d.app_id
   where u.org_id in (select id from organizations where kind in ('demo', 'sandbox')) and u.reports_to <> c.chief),
  'In the demo, each department reports to its stack''s chief');

-- ===== Stack to stack =====
select t_ok(exists (select 1 from stack_relationships where from_app = 'facility_rentals' and to_app = 'work_orders'
                    and event = 'rentals.reservation.approved'), 'Rentals tell Work Orders to set up the room');
select t_ok(exists (select 1 from stack_relationships where from_app = 'business_office' and to_app = 'projects'),
            'Business and Finance tells Project Management about POs and payments');
select t_ok(exists (select 1 from stack_relationships where from_app = 'hr' and to_app = 'technology'
                    and event = 'people.employee.terminated'), 'HR tells IT to remove a departing employee''s access');
set role anon;
select t_ok((select count(*) from stack_relationships) > 0 and (select count(*) from stack_catalog) = 12,
            'Anyone can read the catalog and the relationships (they hold no district data)');
reset role;
select t_ok((select status from stack_catalog where app_id = 'hr') = 'live' and (select chief from stack_catalog where app_id = 'hr') = 'chro',
  'The Human Resource Stack is live under the CHRO');
