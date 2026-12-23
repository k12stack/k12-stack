-- Chiefs and stacks: every stack has one chief, every department and module belongs to one stack, and stacks
-- relate only through events.
\set A 'a0000000-0000-0000-0000-000000000001'

-- ===== The catalog =====
-- 0098: a district's chief tier is its own. These assert the INVARIANTS that must hold however a district
-- arranges itself, not a fixed assignment -- a district may rename an office, invent one, or fold a stack under
-- another chief, and none of that may break the model.
select t_ok((select count(*) from chief_defaults) >= 1, 'There is a default tier of chief offices to start from');
select t_ok(exists (select 1 from chief_defaults where id = 'cfo'),
            'The CFO is in it, and is required: finance and legal settings bind to one accountable office');
select t_ok(not exists (select 1 from stack_catalog where default_chief is not null
                          and default_chief not in (select id from chief_defaults)),
            'Every stack''s suggested office is one the default tier actually offers');
select t_ok(not exists (select 1 from settings where owner not in ('architect', 'board', 'cfo') and owner not like 'department:%'),
            'No setting is owned by a chief office: ownership is architect, board, the CFO, or a department (0008)');
select t_ok(not exists (select 1 from catalog_departments d where d.stack_id not in (select id from stacks)),
            'Every department points at a module that exists');
select t_ok(not exists (select 1 from catalog_departments d
                        group by d.department_id having count(distinct d.app_id) > 1),
            'No department belongs to two stacks');
select t_ok(not exists (select 1 from stacks s
                        where (select count(distinct app_id) from catalog_departments where stack_id = s.id) > 1),
            'No module belongs to two stacks');
select t_ok((select app_id from catalog_departments where stack_id = 'student') = 'student_records'
            and (select app_id from catalog_departments where stack_id = 'employee') = 'campus',
            'Student records and employee self-service are separate stacks with separate modules (0099)');
select t_ok((select name from stacks where id = 'student') = 'Student Records', 'The student module is named for what it holds');
select t_ok(not exists (select 1 from stack_catalog where app_id = 'purchasing')
            and (select string_agg(department_id, ',' order by sort) from catalog_departments where app_id = 'business_office') = 'purchasing,accounts_payable,payroll',
            'Purchasing (and Payroll, 0142) are departments of the Business and Finance Stack, not stacks of their own');
select t_ok(not exists (select 1 from stack_catalog c where not exists (select 1 from catalog_departments d where d.app_id = c.app_id)),
            'Every stack has at least one department');
select t_ok((select count(*) from catalog_departments) = (select count(distinct stack_id) from catalog_departments),
            'No database module belongs to two stacks');

-- ===== Every organization's chart is its own, and still sound =====
-- What may NOT be asserted any more: which office a department reports to. A district renames offices, invents its
-- own, and moves departments between them (save_org_unit, assign_department_to_chief). What must hold is that
-- whatever it arranges is a complete, resolvable chart.
select t_ok(not exists (
  select 1 from org_units u
   where u.org_id in (select id from organizations where kind in ('demo', 'sandbox'))
     and u.kind = 'department'
     and not exists (select 1 from org_units c where c.org_id = u.org_id and c.id = u.reports_to
                       and c.kind in ('chief', 'superintendent'))),
  'Every department reports to an office that exists, whichever one the district chose');
select t_ok(not exists (select 1 from org_units u where u.org_id = :'A' and u.id = 'supt')
            or exists (select 1 from org_units where org_id = :'A' and id = 'cfo' and kind = 'chief'),
            'A set-up district has the CFO office, because finance settings bind to it');
-- and the stack a department belongs to resolves to whoever the district put over it
select t_ok(not exists (select 1 from org_units u where u.org_id = :'A' and u.id = 'student_services')
            or (select count(*) from stack_chiefs() where app_id = 'student_records') = 1,
            'Student Records resolves to exactly one office in the demo, from the chart rather than the catalog');

-- ===== Stack to stack =====
select t_ok(exists (select 1 from stack_relationships where from_app = 'facility_rentals' and to_app = 'work_orders'
                    and event = 'rentals.reservation.approved'), 'Rentals tell Work Orders to set up the room');
select t_ok(exists (select 1 from stack_relationships where from_app = 'business_office' and to_app = 'projects'),
            'Business and Finance tells Project Management about POs and payments');
select t_ok(exists (select 1 from stack_relationships where from_app = 'hr' and to_app = 'business_office'
                    and event = 'people.employee.notice_given'), 'HR tells Payroll the last day as soon as it is known (0350)');
select t_ok(not exists (select 1 from stack_relationships where purpose like 'Not built%') and (select count(*) from stack_relationships where event in
              ('people.employee.hired', 'procurement.contract.limit_reached')) >= 2,
            'Core, Stacks lists no hand-off with nothing behind it (0355)');
select t_ok((select bool_and(purpose like 'Open that ticket%') from stack_relationships where event = 'people.employee.terminated' and to_app = 'technology'),
            'Technology hears of a leaver for the accounts outside K12 Stack; Core ends access itself (0350)');
set role anon;
select t_ok((select count(*) from stack_relationships) > 0 and (select count(*) from stack_catalog) = 17,
            'Anyone can read the catalog and the relationships (they hold no district data)');
reset role;
select t_ok((select status from stack_catalog where app_id = 'hr') = 'live' and (select default_chief from stack_catalog where app_id = 'hr') = 'chro',
  'The Human Resource Stack is live under the CHRO');
