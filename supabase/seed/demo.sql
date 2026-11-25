-- K12 Stack demo district. SYNTHETIC DATA ONLY. Run once, after every migration, in a DEMO project.
-- Never run this in a district's real database: it turns on demo logins.
--
-- The app opens on the stacks. Each stack has demo roles (clerk, manager, director) a visitor can switch between,
-- so approvals and separation of duties can be seen working. Nothing here has a password.
--
-- Part 1 loads reference data directly. Part 2 runs real workflows through the same server functions the app uses
-- (requisitions, POs, receiving, invoices, payment runs, work orders, inspections, bookings, project commitments),
-- acting as the demo staff, so every number on every screen came from the real rules and events.
-- Safe to run again: Part 1 updates what is there; Part 2 runs only once.

begin;

-- The demo district is the first organization (created by migration 0011). Trusted seed code works inside it.
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set name = 'Demo ISD (synthetic)', slug = 'demo', kind = 'demo', public_slug_dashboard = true,
       terms_accepted_at = coalesce(terms_accepted_at, now()),
       seeded_at = coalesce(seeded_at, now())   -- sandboxes move the demo's dates forward from here
 where id = 'a0000000-0000-0000-0000-000000000001';

-- Part 1 runs behind the district wall, as the role every server function uses, so it can only touch the demo
-- district. (The SQL editor's own role owns the tables and would otherwise see every district and sandbox.)
set local role k12_app;

update settings set value = '"Demo ISD (synthetic)"' where key = 'district_name';
update settings set value = '"DEMO"' where key = 'district_short';
update settings set value = 'true' where key = 'demo_mode';
update settings set value = '"RENT"' where key = 'rental_revenue_account';

-- ===========================================================================
-- Part 1. Reference data
-- ===========================================================================

-- Org chart
insert into org_units (id, name, kind, reports_to) values
  ('board','Board of Trustees','board',null), ('supt','Superintendent','superintendent','board'),
  ('coo','Chief Operations Officer','chief','supt'), ('cfo','Chief Financial Officer','chief','supt'),
  ('chro','Chief Human Resources Officer','chief','supt'), ('cto','Chief Technology Officer','chief','supt'),
  ('cos','Chief of Staff','chief','supt'), ('cco','Chief Communications Officer','chief','supt'),
  ('maintenance','Maintenance','department','coo'), ('facility_rentals','Facility Rentals','department','coo'),
  ('construction','Construction and Capital Projects','department','coo'),
  ('purchasing','Purchasing','department','cfo'), ('accounts_payable','Accounts Payable','department','cfo')
on conflict do nothing;
insert into department_stacks values ('maintenance','facilities'), ('facility_rentals','rentals'), ('construction','capital'),
  ('purchasing','procurement'), ('accounts_payable','finance') on conflict do nothing;

-- Demo staff (demo = true: only demo sessions can act as them)
insert into people (id, full_name, title, level, email, demo) values
  ('d0000000-0000-0000-0000-000000000001','Demo System Architect','System Architect',6,'core@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000002','Demo Finance Chief','Chief Financial Officer',4,'cfo@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000003','Demo Operations Chief','Chief Operations Officer',4,'coo@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000004','Demo AP Manager','Accounts Payable Manager',3,'finance@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000005','Demo Purchasing Manager','Purchasing Manager',3,'procurement@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000006','Demo Maintenance Director','Director of Maintenance',3,'facilities@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000007','Demo Rentals Director','Director of Facility Rentals',3,'rentals@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000008','Demo Construction Director','Director of Construction',3,'capital@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-000000000009','Demo HVAC Technician','HVAC Technician',2,'tech@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-00000000000a','Demo AP Clerk','AP Clerk',2,'apclerk@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-00000000000b','Demo Buyer','Buyer',2,'buyer@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-00000000000c','Demo Rentals Coordinator','Rentals Coordinator',2,'rentcoord@demo.k12stack.org',true),
  ('d0000000-0000-0000-0000-00000000000d','Demo Project Manager','Project Manager',3,'pm@demo.k12stack.org',true)
on conflict (id) do update set full_name = excluded.full_name, title = excluded.title, level = excluded.level, demo = true;

update org_units set head_person = 'd0000000-0000-0000-0000-000000000002' where id = 'cfo' and head_person is null;
update org_units set head_person = 'd0000000-0000-0000-0000-000000000003' where id = 'coo' and head_person is null;

insert into role_assignments (person_id, department_id, role, supervisor) values
  ('d0000000-0000-0000-0000-000000000004','accounts_payable','Manager','d0000000-0000-0000-0000-000000000002'),
  ('d0000000-0000-0000-0000-00000000000a','accounts_payable','Clerk','d0000000-0000-0000-0000-000000000004'),
  ('d0000000-0000-0000-0000-000000000005','purchasing','Manager','d0000000-0000-0000-0000-000000000002'),
  ('d0000000-0000-0000-0000-00000000000b','purchasing','Specialist','d0000000-0000-0000-0000-000000000005'),
  ('d0000000-0000-0000-0000-000000000006','maintenance','Director','d0000000-0000-0000-0000-000000000003'),
  ('d0000000-0000-0000-0000-000000000009','maintenance','Clerk','d0000000-0000-0000-0000-000000000006'),
  ('d0000000-0000-0000-0000-000000000007','facility_rentals','Director','d0000000-0000-0000-0000-000000000003'),
  ('d0000000-0000-0000-0000-00000000000c','facility_rentals','Specialist','d0000000-0000-0000-0000-000000000007'),
  ('d0000000-0000-0000-0000-000000000008','construction','Director','d0000000-0000-0000-0000-000000000003'),
  ('d0000000-0000-0000-0000-00000000000d','construction','Manager','d0000000-0000-0000-0000-000000000008')
on conflict (person_id, department_id) do nothing;

insert into authority_rules (action, person_id, note)
select a, 'd0000000-0000-0000-0000-000000000002', 'Demo finance chief'
from unnest(array['finance.settings.set','finance.board_threshold.set','capital.funding.save']) a
where not exists (select 1 from authority_rules r where r.action = a and r.person_id = 'd0000000-0000-0000-0000-000000000002');

-- Campuses and other places
insert into records (kind, key, name, data, owner_stack) values
  ('location','RBE','Riverbend Elementary (demo)','{"zone":"1","aliases":["Riverbend"],"condition":82}','facilities'),
  ('location','LMS','Lakeview Middle (demo)','{"zone":"2","aliases":["Lakeview"],"condition":71}','facilities'),
  ('location','FHS','Founders High (demo)','{"zone":"1","aliases":["Founders"],"condition":88}','facilities'),
  ('location','CCE','Cypress Creek Elementary (demo)','{"zone":"3","aliases":["Cypress Creek"],"condition":64}','facilities'),
  ('location','OPM','Oak Park Middle (demo)','{"zone":"2","aliases":["Oak Park"],"condition":79}','facilities'),
  ('location','PGE','Pecan Grove Elementary (demo)','{"zone":"3","aliases":["Pecan Grove"],"condition":91}','facilities'),
  ('location','WH-MAIN','Central warehouse (demo)','{}','procurement')
on conflict (org_id, kind, key) do nothing;

-- Account codes (Texas FASRG-style: fund-function-object, synthetic)
insert into records (kind, key, name, owner_stack) values
  ('account_code','SUP','199-51-6319 Maintenance supplies (demo)','finance'),
  ('account_code','HVACP','199-51-6249 HVAC repair parts (demo)','finance'),
  ('account_code','CONTR','199-51-6299 Contracted maintenance (demo)','finance'),
  ('account_code','CUST','199-51-6399 Custodial supplies (demo)','finance'),
  ('account_code','UTIL','199-51-6259 Utilities, electricity (demo)','finance'),
  ('account_code','INSTR','199-11-6399 Instructional supplies (demo)','finance'),
  ('account_code','RENT','199-00-5744 Facility rental revenue (demo)','finance'),
  ('account_code','BOND-A','6xx Bond Proposition A (demo)','finance'),
  ('account_code','BOND-B','6xx Bond Proposition B (demo)','finance')
on conflict (org_id, kind, key) do nothing;

insert into budget_lines (account, fiscal_year, amount, is_grant)
select id, fiscal_year(), amt, false from records r
join (values ('SUP', 250000), ('HVACP', 180000), ('CONTR', 420000), ('CUST', 95000), ('UTIL', 1200000), ('INSTR', 60000),
             ('BOND-A', 40000000), ('BOND-B', 6000000)) v(k, amt) on r.key = v.k and r.kind = 'account_code'
on conflict do nothing;

-- Vendors and contracts
insert into records (kind, key, name, owner_stack) values
  ('vendor','V-COASTAL','Coastal HVAC Supply (demo)','procurement'),
  ('vendor','V-LONESTAR','Lone Star School Supply (demo)','procurement'),
  ('vendor','V-BUILDCO','Gulf Coast Builders (demo)','procurement'),
  ('vendor','V-BRIGHT','Brightline Electrical (demo)','procurement'),
  ('vendor','V-CLEANCO','Bayou Janitorial Products (demo)','procurement'),
  ('vendor','V-POWER','Texas Gridline Energy (demo)','procurement'),
  ('vendor','V-ARCH','Brazos Design Group (demo)','procurement'),
  ('vendor','V-ROOF','Prairie Roofing (demo)','procurement'),
  ('contract','K-2240','Classroom and office supplies','procurement'),
  ('contract','K-HVAC-7','HVAC parts and filters','procurement'),
  ('contract','K-ELEC-3','Electrical services, on call','procurement'),
  ('contract','K-JAN-1','Custodial chemicals and paper','procurement'),
  ('contract','K-CMAR-1','CMAR GMP, Riverbend renovation','procurement'),
  ('contract','K-AE-4','Architect, Lakeview Middle addition','procurement')
on conflict (org_id, kind, key) do nothing;
insert into vendor_profiles (vendor, w9_on_file, ciq_on_file, basis, exempt)
select r.id, x.w9, x.ciq, x.basis, x.ex from records r
join (values ('V-COASTAL',true,true,'Cooperative contract',false), ('V-LONESTAR',true,true,'Cooperative contract',false),
             ('V-BUILDCO',true,true,'CMAR, board approved',false), ('V-BRIGHT',true,false,'Competitive sealed proposal',false),
             ('V-CLEANCO',true,true,'Cooperative contract',false), ('V-POWER',true,true,'Utility, exempt',true),
             ('V-ARCH',true,true,'Professional services, Gov''t Code 2254',false), ('V-ROOF',false,false,'None on file',false)) x(k, w9, ciq, basis, ex)
  on r.kind = 'vendor' and r.key = x.k
on conflict do nothing;
insert into contract_terms (contract, vendor, what, method, nte, spent_before, starts, ends, board_action)
select c.id, v.id, x.what, x.method, x.nte, x.spent, current_date - x.age, current_date + x.left_days, x.ba
from (values ('K-2240','V-LONESTAR','Classroom and office supplies','Cooperative contract',450000,402000,400,400,'MIN-DEMO item 9'),
             ('K-HVAC-7','V-COASTAL','HVAC parts and filters','Cooperative contract',300000,96000,300,430,'MIN-DEMO item 7'),
             ('K-ELEC-3','V-BRIGHT','Electrical services, on call','Competitive sealed proposal',250000,61000,330,35,'MIN-DEMO item 15'),
             ('K-JAN-1','V-CLEANCO','Custodial chemicals and paper','Cooperative contract',180000,40000,200,530,'MIN-DEMO item 3'),
             ('K-CMAR-1','V-BUILDCO','CMAR GMP, Riverbend renovation','Construction manager at risk',30000000,0,120,600,'MIN-DEMO item 12'),
             ('K-AE-4','V-ARCH','Architect, Lakeview Middle addition','Professional services',1900000,0,90,700,'MIN-DEMO item 13')
     ) x(ck, vk, what, method, nte, spent, age, left_days, ba)
join records c on c.kind = 'contract' and c.key = x.ck join records v on v.kind = 'vendor' and v.key = x.vk
on conflict do nothing;

-- Parts and stock
insert into records (kind, key, name, owner_stack) values
  ('item','P-FILTER','HVAC filter 20x25x2','procurement'), ('item','P-MOTOR','Condenser fan motor, 1/2 hp','procurement'),
  ('item','P-BELT','V-belt A42','procurement'), ('item','P-LED','LED tube, 4 ft, 15 W','procurement'),
  ('item','P-FLUSH','Flush valve rebuild kit','procurement'), ('item','P-TILE','Ceiling tile, 2x4','procurement'),
  ('item','P-CAP','Run capacitor 45/5 uF','procurement')
on conflict (org_id, kind, key) do nothing;
insert into inventory (item, location, on_hand, reorder_point, reorder_qty, unit_cost)
select i.id, w.id, x.oh, x.rp, x.rq, x.uc
from (values ('P-FILTER',140,60,200,12.50), ('P-MOTOR',2,2,4,1280), ('P-BELT',18,10,24,9.75), ('P-LED',220,100,300,6.40),
             ('P-FLUSH',6,8,24,38.00), ('P-TILE',40,30,96,4.10), ('P-CAP',9,6,12,22.00)) x(ik, oh, rp, rq, uc)
join records i on i.kind = 'item' and i.key = x.ik join records w on w.kind = 'location' and w.key = 'WH-MAIN'
on conflict do nothing;

-- Assets (with replacement values, for FCI)
insert into records (kind, key, name, owner_stack) values
  ('asset','RTU-3','RTU-3 rooftop unit, 15 ton','facilities'), ('asset','CH-1','Chiller CH-1, 300 ton','facilities'),
  ('asset','AHU-2','AHU-2, gym','facilities'), ('asset','BLR-1','Boiler B-1','facilities'),
  ('asset','RTU-7','RTU-7 rooftop unit, 10 ton','facilities'), ('asset','GEN-1','Emergency generator, 150 kW','facilities'),
  ('asset','FA-PNL','Fire alarm panel','facilities'), ('asset','ELEV-1','Hydraulic elevator','facilities'),
  ('asset','CT-1','Cooling tower CT-1','facilities'), ('asset','WH-2','Water heater, 100 gal','facilities'),
  ('asset','ROOF-G','Gym roof, modified bitumen','facilities'), ('asset','RTU-12','RTU-12 rooftop unit, 7.5 ton','facilities')
on conflict (org_id, kind, key) do nothing;
insert into asset_details (asset, location, cost, acquired, life_years, source, category, make, model, pm_interval_days, next_pm, replacement_cost)
select a.id, l.id, x.cost, current_date - x.age, x.life, 'Demo', x.cat, x.make, x.model, x.pm_int, current_date + x.pm, x.repl
from (values ('RTU-3','RBE',38500,3000,20,'HVAC','Trane','Voyager',90,5,45000),
             ('CH-1','LMS',412000,7300,20,'HVAC','Carrier','AquaEdge',90,-3,450000),
             ('AHU-2','RBE',64000,5100,20,'HVAC','Daikin','Vision',90,12,82000),
             ('BLR-1','LMS',96000,9200,25,'HVAC','Lochinvar','Crest',180,40,120000),
             ('RTU-7','CCE',29000,6900,15,'HVAC','Lennox','Energence',90,-11,38000),
             ('GEN-1','FHS',88000,4000,25,'Electrical','Generac','SG150',30,2,110000),
             ('FA-PNL','OPM',42000,4000,15,'Life safety','Notifier','NFS2-3030',365,90,55000),
             ('ELEV-1','FHS',120000,8000,25,'Elevator','Otis','HydroFit',30,-1,160000),
             ('CT-1','LMS',140000,6200,20,'HVAC','BAC','Series 3000',30,6,175000),
             ('WH-2','PGE',6200,4100,12,'Plumbing','A.O. Smith','BTH-100',180,70,8500),
             ('ROOF-G','CCE',310000,7000,20,'Roofing','GAF','Ruberoid',180,20,420000),
             ('RTU-12','OPM',21000,1200,15,'HVAC','Carrier','WeatherMaker',90,30,26000)
     ) x(ak, lk, cost, age, life, cat, make, model, pm_int, pm, repl)
join records a on a.kind = 'asset' and a.key = x.ak join records l on l.kind = 'location' and l.key = x.lk
on conflict (asset) do update set location = excluded.location, category = excluded.category, make = excluded.make, model = excluded.model,
  pm_interval_days = excluded.pm_interval_days, replacement_cost = excluded.replacement_cost;

insert into inspection_points (template, location, area)
select x.t, l.id, x.area from (values
  ('fire_extinguisher','RBE','B-hall by room 204'), ('fire_extinguisher','RBE','Cafeteria kitchen'), ('fire_extinguisher','FHS','Science wing'),
  ('fire_extinguisher','LMS','Gym lobby'), ('aed','LMS','Front office'), ('aed','FHS','Field house'), ('aed','CCE','Nurse office'),
  ('playground','RBE','Main playground'), ('playground','CCE','Pre-K playground'), ('exit_lighting','OPM','Auditorium'),
  ('hvac_filter','RBE','RTU-3'), ('roof','CCE','Gym roof')) x(t, lk, area)
join records l on l.kind = 'location' and l.key = x.lk
on conflict do nothing;

-- Facility Rentals: venues and renter organizations
insert into venues (location, name, kind, capacity, rates, deposit, custodial_rate, hvac_zone)
select l.id, x.name, x.kind, x.cap, x.rates::jsonb, x.dep, 40, x.zone
from (values ('RBE','Main gym','Gym',300,'{"District partner":0,"Nonprofit":50,"Commercial":120}',100,'RBE-AHU-2'),
             ('RBE','Cafeteria','Cafeteria',250,'{"District partner":0,"Nonprofit":40,"Commercial":95}',100,'RBE-RTU-3'),
             ('FHS','Auditorium','Auditorium',900,'{"District partner":0,"Nonprofit":150,"Commercial":350}',500,'FHS-AHU-1'),
             ('FHS','Competition gym','Gym',1200,'{"District partner":0,"Nonprofit":90,"Commercial":220}',250,'FHS-AHU-4'),
             ('LMS','Practice field','Field',200,'{"District partner":0,"Nonprofit":35,"Commercial":80}',100,null),
             ('OPM','Library','Library',60,'{"District partner":0,"Nonprofit":30,"Commercial":70}',100,'OPM-RTU-12')
     ) x(lk, name, kind, cap, rates, dep, zone)
join records l on l.kind = 'location' and l.key = x.lk
on conflict (location, name) do nothing;
insert into rental_orgs (id, name, status, rate_class, insurance_expires) values
  ('d0000000-0000-0000-0000-0000000000a1','Demo Soccer Club (synthetic)','Verified','Nonprofit', current_date + 365),
  ('d0000000-0000-0000-0000-0000000000a2','Riverbend PTA (synthetic)','Verified','District partner', current_date + 300),
  ('d0000000-0000-0000-0000-0000000000a3','Gulf Coast Volleyball LLC (synthetic)','Verified','Commercial', current_date + 200),
  ('d0000000-0000-0000-0000-0000000000a4','Grace Community Choir (synthetic)','Verified','Nonprofit', current_date + 45),
  ('d0000000-0000-0000-0000-0000000000a5','Sugar Creek Robotics (synthetic)','Pending','Nonprofit', null)
on conflict do nothing;

-- Capital Projects: a bond program, two propositions, bond sales, four projects
insert into capital_programs (id, name, kind, election_date, board_action) values
  ('DEMO-BOND','Demo Bond Program (synthetic)','Bond', current_date - 900, 'Order calling the election, MIN-DEMO item 4')
on conflict do nothing;
insert into funding_sources (id, program, name, kind, authorized, purpose, account)
select x.id, 'DEMO-BOND', x.name, 'Bond proposition', x.auth, x.purpose, (select id from records where kind = 'account_code' and key = x.acct)
from (values ('DEMO-A','Proposition A: schools and renovations',100000000,'New schools, renovations, land','BOND-A'),
             ('DEMO-B','Proposition B: technology',10000000,'Technology equipment and infrastructure','BOND-B')) x(id, name, auth, purpose, acct)
on conflict do nothing;
insert into bond_series (id, funding_source, sale_date, par_amount, note) values
  ('DEMO-2025A','DEMO-A', current_date - 700, 45000000, 'Series 2025A (synthetic)'),
  ('DEMO-2025B','DEMO-B', current_date - 700, 4000000, 'Series 2025B (synthetic)'),
  ('DEMO-2026A','DEMO-A', current_date - 200, 30000000, 'Series 2026A (synthetic)')
on conflict do nothing;
insert into capital_projects (id, program, name, location, delivery_method, phase, manager, starts, substantial_completion)
select x.id, 'DEMO-BOND', x.name, l.id, x.dm, x.phase, x.mgr::uuid, current_date + x.s, current_date + x.sc
from (values ('CP-DEMO1','Riverbend Elementary renovation','RBE','Construction manager at risk','Construction','d0000000-0000-0000-0000-000000000008',-200,540),
             ('CP-DEMO2','Lakeview Middle classroom addition','LMS','Competitive sealed proposals','Design','d0000000-0000-0000-0000-00000000000d',-90,800),
             ('CP-DEMO3','Cypress Creek roof replacement','CCE','Competitive sealed proposals','Procurement','d0000000-0000-0000-0000-00000000000d',-30,250),
             ('CP-DEMO4','District-wide camera upgrade','FHS','Cooperative purchasing','Closeout','d0000000-0000-0000-0000-000000000008',-500,-20)
     ) x(id, name, lk, dm, phase, mgr, s, sc)
join records l on l.kind = 'location' and l.key = x.lk
on conflict do nothing;
insert into project_budget (project, cost_code, funding_source, amount)
select * from (values
  ('CP-DEMO1','01-100','DEMO-A',2500000::numeric), ('CP-DEMO1','01-200','DEMO-A',400000), ('CP-DEMO1','02-100','DEMO-A',30000000),
  ('CP-DEMO1','03-100','DEMO-A',900000), ('CP-DEMO1','09-100','DEMO-A',1500000), ('CP-DEMO1','04-100','DEMO-B',800000),
  ('CP-DEMO2','01-100','DEMO-A',1900000), ('CP-DEMO2','01-200','DEMO-A',250000), ('CP-DEMO2','02-100','DEMO-A',21000000), ('CP-DEMO2','09-100','DEMO-A',1100000),
  ('CP-DEMO3','01-100','DEMO-A',180000), ('CP-DEMO3','02-100','DEMO-A',2400000), ('CP-DEMO3','09-100','DEMO-A',200000),
  ('CP-DEMO4','04-100','DEMO-B',2600000), ('CP-DEMO4','09-100','DEMO-B',150000)) b(project, cost_code, funding_source, amount)
on conflict do nothing;
insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, approved_by)
select b.project, b.cost_code, b.funding_source, b.amount, 'Original', 'Board-approved project budget (demo)', 'd0000000-0000-0000-0000-000000000008'
from project_budget b where b.project like 'CP-DEMO%'
  and not exists (select 1 from budget_changes c where c.project = b.project and c.cost_code = b.cost_code and c.funding_source = b.funding_source and c.kind = 'Original');

-- ===========================================================================
-- The demo logins: grouped by stack, with the role each stack opens as
-- ===========================================================================
delete from renter_accounts where demo;
delete from demo_sessions;
delete from demo_personas where key not in ('core','bo_ap_manager','bo_ap_clerk','bo_finance_chief','pur_manager','pur_buyer','pur_requester',
  'wo_director','wo_tech','wo_chief','fr_director','fr_coordinator','fr_renter','pm_director','pm_manager','pm_chief');
insert into demo_personas (key, stack, role_label, is_default, label, description, person, renter_org, sort) values
  ('core','core','System Architect',true,'Core Stack','Accounts, org chart, departments to chiefs, job titles, approval paths, settings, bulk import','d0000000-0000-0000-0000-000000000001',null,1),
  ('bo_ap_manager','business_office','AP Manager',true,'Finance and Business Office Stack','Approves invoices and builds payment runs','d0000000-0000-0000-0000-000000000004',null,10),
  ('bo_ap_clerk','business_office','AP Clerk',false,'Finance and Business Office Stack','Enters and codes invoices','d0000000-0000-0000-0000-00000000000a',null,11),
  ('bo_finance_chief','business_office','Finance chief',false,'Finance and Business Office Stack','Second approvals, payment release, budgets','d0000000-0000-0000-0000-000000000002',null,12),
  ('pur_manager','business_office','Purchasing Manager',false,'Finance and Business Office Stack','Contracts, vendors and inventory','d0000000-0000-0000-0000-000000000005',null,20),
  ('pur_buyer','business_office','Buyer',false,'Finance and Business Office Stack','Vendors, contracts and stock','d0000000-0000-0000-0000-00000000000b',null,21),
  ('pur_requester','business_office','Campus requester',false,'Finance and Business Office Stack','Requests purchases and receives goods','d0000000-0000-0000-0000-000000000009',null,22),
  ('wo_director','work_orders','Director of Maintenance',true,'Work Order Stack','Dispatch, approvals, PM and campus health','d0000000-0000-0000-0000-000000000006',null,30),
  ('wo_tech','work_orders','HVAC Technician',false,'Work Order Stack','Works orders, issues parts, records inspections','d0000000-0000-0000-0000-000000000009',null,31),
  ('wo_chief','work_orders','Operations chief',false,'Work Order Stack','Oversight across Maintenance, Rentals and Construction','d0000000-0000-0000-0000-000000000003',null,32),
  ('fr_director','facility_rentals','Director of Facility Rentals',true,'Facility Rental Stack','Approvals, fee waivers, venues and rates','d0000000-0000-0000-0000-000000000007',null,40),
  ('fr_coordinator','facility_rentals','Rentals Coordinator',false,'Facility Rental Stack','Bookings, insurance checks, payments','d0000000-0000-0000-0000-00000000000c',null,41),
  ('fr_renter','facility_rentals','Outside renter',false,'Facility Rental Stack','A community group booking a gym',null,'d0000000-0000-0000-0000-0000000000a1',42),
  ('pm_director','projects','Director of Construction',true,'Project Management Stack','Bond program, budgets, transfers, commitments','d0000000-0000-0000-0000-000000000008',null,50),
  ('pm_manager','projects','Project Manager',false,'Project Management Stack','Project budgets, requisitions and commitments','d0000000-0000-0000-0000-00000000000d',null,51),
  ('pm_chief','projects','Operations chief',false,'Project Management Stack','Program oversight','d0000000-0000-0000-0000-000000000003',null,52)
on conflict (key) do update set stack = excluded.stack, role_label = excluded.role_label, is_default = excluded.is_default,
  label = excluded.label, description = excluded.description, person = excluded.person, renter_org = excluded.renter_org, sort = excluded.sort;

reset role;

-- ===========================================================================
-- Part 2. Real workflows, run once, acting as the demo staff
-- ===========================================================================
create or replace function pg_temp.act(p_persona text) returns void language sql as $$
  update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000ff'
$$;
create or replace function pg_temp.ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ? 'allowed' and (j ->> 'allowed') = 'false') then
    raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result');
  end if;
  return j;
end $$;

do $$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  r jsonb; req text[] := '{}'; po text[] := '{}'; inv text[] := '{}'; wo text[] := '{}'; res text[] := '{}';
  x record; i int; run text; v_id text;
begin
  if exists (select 1 from requisitions where title like '%(demo)') then
    raise notice 'Demo workflows already loaded; skipping Part 2.';
    return;
  end if;

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'wo_tech');

  -- ---------- Purchasing: requisitions from Maintenance, approved by the director, received by the tech ----------
  perform pg_temp.act('wo_tech');
  for x in select * from (values
      (1, 'HVAC filters, 20x25x2, 200 each (demo)', 'HVACP', 'V-COASTAL', 2500),
      (2, 'Condenser fan motors, 4 each (demo)', 'HVACP', 'V-COASTAL', 5120),
      (3, 'LED tube retrofit, Founders gym (demo)', 'SUP', 'V-BRIGHT', 8400),
      (4, 'Restroom flush valves and kits (demo)', 'SUP', 'V-COASTAL', 3800),
      (5, 'Custodial chemicals, quarterly order (demo)', 'CUST', 'V-CLEANCO', 6300),
      (6, 'Classroom supplies, spring order (demo)', 'INSTR', 'V-LONESTAR', 52000),
      (7, 'Gym roof repair, Lakeview (demo)', 'CONTR', 'V-ROOF', 38000),
      (8, 'Chiller CH-1 compressor overhaul (demo)', 'HVACP', 'V-COASTAL', 41000)) v(n, title, acct, vendor, amt) order by n loop
    r := submit_requisition(x.title, 'maintenance', x.acct, x.vendor, x.amt);   -- the checks may stop or hold it: that is the point
    if r ->> 'id' is null then raise exception 'Demo seed: requisition % was not saved (%)', x.n, r ->> 'reason'; end if;
    req := req || (r ->> 'id');
  end loop;

  perform pg_temp.act('wo_director');
  for i in 1..4 loop
    r := pg_temp.ok(approve_requisition(req[i]), 'approve requisition ' || i);
    po := po || (select id from purchase_orders where requisition = req[i]);
  end loop;
  r := approve_requisition(req[8]);   -- over the director's limit or needing a second look: stays as the rules decide

  perform pg_temp.act('wo_tech');
  for i in 1..3 loop
    r := pg_temp.ok(receive_po(po[i], 'Received complete at the warehouse (demo)'), 'receive PO ' || i);
  end loop;

  -- ---------- Accounts payable: the clerk enters, the manager approves, the finance chief releases ----------
  perform pg_temp.act('bo_ap_clerk');
  r := pg_temp.ok(enter_invoice('V-COASTAL', 'CH-88213', current_date - 6, 2500, 0, po[1]), 'invoice 1');            inv := inv || (r ->> 'id');
  r := pg_temp.ok(enter_invoice('V-COASTAL', 'CH-88347', current_date - 4, 5480, 0, po[2]), 'invoice 2 (over PO)');   inv := inv || (r ->> 'id');
  r := pg_temp.ok(enter_invoice('V-BRIGHT', 'BL-1043', current_date - 3, 8400, 0, po[3]), 'invoice 3');               inv := inv || (r ->> 'id');
  r := pg_temp.ok(enter_invoice('V-COASTAL', 'CH-88401', current_date - 2, 3800, 0, po[4]), 'invoice 4 (not received)'); inv := inv || (r ->> 'id');
  r := pg_temp.ok(enter_invoice('V-COASTAL', 'CH88213', current_date - 1, 2500, 0, po[1]), 'invoice 5 (duplicate)');  inv := inv || (r ->> 'id');
  r := pg_temp.ok(enter_invoice('V-POWER', 'TG-2026-10', current_date - 9, 84250, 0, null, 'Utilities', 'UTIL'), 'invoice 6 (utility)'); inv := inv || (r ->> 'id');
  r := pg_temp.ok(enter_invoice('V-POWER', 'TG-2026-09', current_date - 40, 91730, 0, null, 'Utilities', 'UTIL'), 'invoice 7 (utility)'); inv := inv || (r ->> 'id');

  perform pg_temp.act('bo_ap_manager');
  for i in 1..array_length(inv, 1) loop
    if (select status from invoices where id = inv[i]) = 'Ready for approval' then
      r := pg_temp.ok(approve_invoice(inv[i]), 'approve invoice ' || i);
    end if;
  end loop;
  -- Invoices at or above the second-approval amount wait for the finance chief (left waiting, to show the queue)

  perform pg_temp.act('bo_ap_manager');
  r := create_payment_run(current_date - 1);
  run := r ->> 'id';
  if run is not null then
    perform pg_temp.act('bo_finance_chief');
    r := pg_temp.ok(release_payment_run(run), 'release payment run');
  end if;
  -- One more ready to pay after the run, so the next run has something in it
  perform pg_temp.act('bo_ap_manager');
  if (select status from invoices where id = inv[3]) = 'Ready for approval' then perform approve_invoice(inv[3]); end if;

  -- ---------- Work orders across the campuses ----------
  perform pg_temp.act('wo_director');
  for x in select * from (values
      (1,'Room too warm','Room 118 at 83°F, RTU-3 short cycling','RBE','RTU-3','High','HVAC','Room 118','Sensor','Building automation alarm',96),
      (2,'Water leak under sink','Restroom B supply line dripping','FHS',null,'High','Plumbing','B-wing restroom','Phone','Custodial lead',30),
      (3,'Gym lights flickering','East bank of high-bay fixtures','FHS',null,'Low','Electrical','Gym','Web form','Athletics office',200),
      (4,'Chiller tripping on high head pressure','CH-1 tripped twice this week','LMS','CH-1','Emergency','HVAC','Mechanical room','Phone','Campus principal',20),
      (5,'Ceiling tiles stained','Three tiles over the library stacks','OPM',null,'Low','General','Library','Web form','Librarian',150),
      (6,'No hot water in kitchen','Water heater pilot out','PGE','WH-2','High','Plumbing','Kitchen','Phone','Cafeteria manager',50),
      (7,'Door closer broken','Front entry door slams','CCE',null,'Medium','General','Front entry','Web form','Front office',70),
      (8,'Roof leak in gym','Water on the court after rain','CCE','ROOF-G','High','Roofing','Gym','Phone','Coach',120),
      (9,'Exit sign out','Auditorium exit by stage left','OPM',null,'Medium','Life safety','Auditorium','Web form','Theater director',40),
      (10,'Playground swing chain worn','South swing set','RBE',null,'Medium','Grounds','Playground','Web form','Assistant principal',300),
      (11,'Generator failed weekly test','Did not transfer within 10 s','FHS','GEN-1','Emergency','Electrical','Generator yard','Sensor','Weekly exercise log',6),
      (12,'Classroom outlet dead','Room 212, two outlets','LMS',null,'Medium','Electrical','Room 212','Web form','Teacher',26),
      (13,'Elevator stuck between floors','Cleared by vendor, needs follow-up','FHS','ELEV-1','High','General','Main elevator','Phone','Campus police',400),
      (14,'AHU-2 belt squeal','Gym air handler noisy at start-up','RBE','AHU-2','Low','HVAC','Gym','Web form','PE teacher',500)
    ) v(n, title, detail, loc, asset, pri, cat, room, ch, req_by, age_h) order by n loop
    r := pg_temp.ok(create_work_order(x.title, x.detail, x.loc, x.asset, x.pri, x.req_by, x.ch,
                    'd0000000-0000-0000-0000-000000000009'::uuid, x.cat, x.room, 'demo-seed-' || x.n, null), 'work order ' || x.n);
    wo := wo || (r ->> 'id');
    update work_orders set created_at = now() - make_interval(hours => x.age_h), due_at = due_at - make_interval(hours => x.age_h)
     where id = (r ->> 'id');
  end loop;
  update work_orders set estimated_cost = v.c from (values (4, 18500), (8, 26000), (11, 4200), (13, 9800), (1, 1200)) v(n, c) where id = wo[v.n];
  perform pg_temp.act('wo_tech');
  perform pg_temp.ok(issue_part(wo[1], 'P-CAP', 'WH-MAIN', 1), 'issue capacitor');
  perform pg_temp.ok(issue_part(wo[14], 'P-BELT', 'WH-MAIN', 2), 'issue belts');
  perform pg_temp.ok(issue_part(wo[2], 'P-FLUSH', 'WH-MAIN', 1), 'issue flush kit');
  perform pg_temp.act('wo_director');
  perform pg_temp.ok(update_work_order(wo[1], 'In progress', null, 'Replaced contactor; monitoring'), 'wo 1 status');
  perform pg_temp.ok(update_work_order(wo[2], 'Dispatched'), 'wo 2 status');
  perform pg_temp.ok(update_work_order(wo[4], 'In progress', null, 'Vendor on site; condenser tubes fouled'), 'wo 4 status');
  perform pg_temp.ok(update_work_order(wo[8], 'On hold', null, 'Waiting on roofing PO'), 'wo 8 status');
  perform pg_temp.ok(update_work_order(wo[11], 'Dispatched'), 'wo 11 status');
  for i in 13..14 loop perform pg_temp.ok(update_work_order(wo[i], 'Completed', null, 'Done (demo)'), 'wo complete ' || i); end loop;
  perform pg_temp.ok(update_work_order(wo[10], 'Completed', null, 'Chain replaced'), 'wo 10 complete');
  update work_orders set completed_at = created_at + interval '20 hours' where id in (wo[10], wo[14]);
  update work_orders set completed_at = created_at + interval '90 hours' where id = wo[13];

  perform pg_temp.act('wo_tech');

  -- Inspections: most pass; one AED fails and opens follow-up work; some are old enough to be overdue
  for x in select p.id, p.template, p.area, t.items, row_number() over (order by p.area) as n
           from inspection_points p join inspection_templates t on t.id = p.template loop
    r := (select jsonb_object_agg(it ->> 'id', case when it ->> 'type' = 'text' then '20x25x2' else 'pass' end) from jsonb_array_elements(x.items) it);
    if x.template = 'aed' and x.area = 'Field house' then r := r || '{"aed3":"fail"}'; end if;
    if x.template = 'playground' and x.area = 'Pre-K playground' then continue; end if;   -- never inspected
    perform pg_temp.ok(record_inspection(x.id, r, 'Monthly check (demo)'), 'inspection ' || x.area);
    if x.n % 4 = 0 then update inspections set performed_at = now() - interval '45 days' where point = x.id; end if;
    if x.n % 4 = 1 then update inspections set performed_at = now() - interval '26 days' where point = x.id; end if;
  end loop;

  -- ---------- Facility Rentals: the coordinator takes requests, the director decides ----------
  for x in select * from (values
      (1,'Main gym','RBE','d0000000-0000-0000-0000-0000000000a1','U10 soccer indoor practice',30,9,18,2,'weekly',6,'approve'),
      (2,'Cafeteria','RBE','d0000000-0000-0000-0000-0000000000a2','PTA fall fundraiser dinner',180,16,17,3,'once',1,'approve'),
      (3,'Competition gym','FHS','d0000000-0000-0000-0000-0000000000a3','Club volleyball tournament',400,23,8,10,'once',1,'approve'),
      (4,'Auditorium','FHS','d0000000-0000-0000-0000-0000000000a4','Winter choir concert',600,26,19,3,'once',1,'waive'),
      (5,'Library','OPM','d0000000-0000-0000-0000-0000000000a1','Coaches certification class',25,12,18,3,'once',1,'request'),
      (6,'Practice field','LMS','d0000000-0000-0000-0000-0000000000a3','Adult flag football league',120,30,19,2,'weekly',4,'request'),
      (7,'Main gym','RBE','d0000000-0000-0000-0000-0000000000a3','Volleyball clinic',60,11,16,2,'once',1,'deny')
    ) v(n, venue, loc, org, ev, att, days_out, hr, hrs, rep, cnt, outcome) order by n loop
    perform pg_temp.act('fr_coordinator');
    r := pg_temp.ok(request_reservation(
           (select v.id from venues v join records l on l.id = v.location where v.name = x.venue and l.key = x.loc),
           x.ev, date_trunc('day', now()) + make_interval(days => x.days_out, hours => x.hr),
           date_trunc('day', now()) + make_interval(days => x.days_out, hours => x.hr + x.hrs), x.att,
           'As is', 0, 0, '{}', null, x.rep, x.cnt, x.org::uuid), 'reservation ' || x.n);
    for v_id in select d ->> 'id' from jsonb_array_elements(r -> 'dates') d where (d ->> 'created')::boolean loop
      perform pg_temp.act('fr_director');
      if x.outcome in ('approve','waive') then perform pg_temp.ok(approve_reservation(v_id), 'approve ' || v_id); end if;
      if x.outcome = 'deny' then perform pg_temp.ok(deny_reservation(v_id, 'Gym floor is being refinished that week; offered the cafeteria instead.'), 'deny ' || v_id); end if;
      if x.outcome = 'waive' then perform pg_temp.ok(waive_rental_fee(v_id, (select (quote ->> 'total')::numeric - (quote ->> 'deposit')::numeric from reservations where id = v_id), 'Free public concert for district families'), 'waive ' || v_id); end if;
      res := res || v_id;
      perform pg_temp.act('fr_coordinator');
    end loop;
  end loop;
  perform pg_temp.act('fr_coordinator');
  for v_id in select r2.id from reservations r2 where r2.status = 'Approved' order by lower(r2.during) limit 4 loop
    perform pg_temp.ok(record_rental_payment(v_id, round((select balance from reservation_balances where reservation = v_id) * case when right(v_id, 1) in ('0','2','4','6','8') then 1 else 0.5 end, 2),
                       'Check', 'Demo check'), 'payment ' || v_id);
  end loop;

  -- ---------- Project Management: transfer, commitments, a capital requisition, pay applications ----------
  perform pg_temp.act('pm_director');
  if not exists (select 1 from project_commitments where project = 'CP-DEMO1' and note = 'GMP 1 (demo)') then   -- older demo seeds loaded it directly
    perform pg_temp.ok(commit_contract_to_project('K-CMAR-1', 'CP-DEMO1', '02-100', 'DEMO-A', 28000000, 'GMP 1 (demo)'), 'commit GMP');
  end if;
  perform pg_temp.ok(commit_contract_to_project('K-AE-4', 'CP-DEMO2', '01-100', 'DEMO-A', 1850000, 'A/E basic services (demo)'), 'commit A/E');
  perform pg_temp.ok(transfer_project_budget('CP-DEMO1', '09-100', '01-200', 'DEMO-A', 150000, 'Added geotechnical testing after soil borings (demo)'), 'transfer');
  perform pg_temp.act('pm_manager');
  r := submit_capital_requisition('CP-DEMO3', '01-100', 'DEMO-A', 'Roof consultant, bid documents (demo)', 'BOND-A', 'V-ARCH', 42000);
  -- Pay applications to date (synthetic actuals, recorded as Finance would post them)
  insert into project_actuals (project, cost_code, funding_source, amount)
  select * from (values ('CP-DEMO1','01-100','DEMO-A',1650000::numeric), ('CP-DEMO1','02-100','DEMO-A',9420000), ('CP-DEMO1','01-200','DEMO-A',210000),
                        ('CP-DEMO2','01-100','DEMO-A',610000), ('CP-DEMO4','04-100','DEMO-B',2480000), ('CP-DEMO4','09-100','DEMO-B',35000)) a;
  insert into project_commitments (project, cost_code, funding_source, amount, contract, note)
  select 'CP-DEMO4', '04-100', 'DEMO-B', 2520000, id, 'Camera installation, cooperative contract (demo)' from records where kind = 'contract' and key = 'K-ELEC-3';

  -- Done: remove the seeding session
  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $$;

-- ===========================================================================
-- Part 3. Project Management phase 2 (migration 0010): contracts, change orders, pay applications paid through
-- Accounts Payable, RFIs and submittals. Runs once, acting as the demo staff.
-- ===========================================================================
update settings set value = 'true' where key = 'public_bond_dashboard';

do $$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  r jsonb; v_cc text; v_ae text; co text; pa text; inv text; run text; x record; ln jsonb; lines jsonb; i int;
  sov constant jsonb := '[{"description":"General conditions","value":2100000},{"description":"Sitework","value":3200000},
    {"description":"Concrete","value":4500000},{"description":"Structural steel","value":3800000},{"description":"Roofing","value":2400000},
    {"description":"Mechanical, electrical, plumbing","value":7600000},{"description":"Finishes","value":3000000},
    {"description":"Fee, bonds and insurance","value":1400000}]';
begin
  if not exists (select 1 from pg_tables where tablename = 'construction_contracts') then
    raise notice 'Run migration 0010 first; skipping Part 3.';
    return;
  end if;
  if exists (select 1 from construction_contracts) then
    raise notice 'Project Management demo already loaded; skipping Part 3.';
    return;
  end if;

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'pm_director') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- Pay applications below post the real spending, so drop the placeholder figures Part 2 loaded for these lines
  delete from project_actuals where invoice is null and ((project = 'CP-DEMO1' and cost_code = '02-100') or (project = 'CP-DEMO2' and cost_code = '01-100'));

  -- Contracts (already committed in Part 2) with retainage at the statutory limit
  r := pg_temp.ok(register_construction_contract('CP-DEMO1', 'K-CMAR-1', 'Construction', 28000000, 5, '02-100', 'DEMO-A', 30), 'register CMAR');
  v_cc := r ->> 'id';
  r := pg_temp.ok(register_construction_contract('CP-DEMO2', 'K-AE-4', 'Professional services', 1850000, 0, '01-100', 'DEMO-A'), 'register A/E');
  v_ae := r ->> 'id';
  perform pg_temp.act('pm_manager');
  perform pg_temp.ok(save_schedule_of_values(v_cc, sov), 'CMAR schedule of values');
  perform pg_temp.ok(save_schedule_of_values(v_ae, '[{"description":"Schematic design","value":280000},{"description":"Design development","value":370000},
    {"description":"Construction documents","value":740000},{"description":"Bidding and award","value":90000},{"description":"Construction administration","value":370000}]'), 'A/E schedule of values');

  -- Change orders: the project manager enters, the director approves
  for x in select * from (values (1, 'Remove and replace unsuitable soils at building pad', 'Unforeseen condition', 185000, 6, true),
                                 (2, 'Substitute LVT for terrazzo in corridors', 'Value engineering', -62000, 0, true),
                                 (3, 'Revise storm drain per RFI response', 'Design error or omission', 96500, 3, true),
                                 (4, 'Add secure entry vestibule', 'Owner request', 420000, 12, false)) v(n, title, reason, amt, days, approve) order by n loop
    perform pg_temp.act('pm_manager');
    r := pg_temp.ok(submit_change_order(v_cc, x.title, x.reason, x.amt, x.days), 'change order ' || x.n);
    if x.approve then
      perform pg_temp.act('pm_director');
      perform pg_temp.ok(approve_change_order(r ->> 'id'), 'approve change order ' || x.n);
      update change_orders set submitted_at = now() - make_interval(days => 70 - x.n * 15), decided_at = now() - make_interval(days => 68 - x.n * 15) where id = r ->> 'id';
    end if;
  end loop;
  perform pg_temp.act('pm_manager');
  perform pg_temp.ok(submit_change_order(v_ae, 'Additional services: design two added classrooms', 'Owner request', 140000, 0), 'A/E change order');

  -- Pay applications: entered by the PM, certified by the operations chief, approved by the director, paid by Finance
  for i in 1..3 loop
    lines := case i
      when 1 then '[{"line":1,"this":350000},{"line":2,"this":2400000},{"line":3,"this":1200000}]'
      when 2 then '[{"line":1,"this":350000},{"line":2,"this":800000},{"line":3,"this":1800000},{"line":4,"this":1100000,"stored":250000}]'
      else '[{"line":1,"this":350000},{"line":3,"this":1000000},{"line":4,"this":1600000},{"line":5,"this":400000},{"line":6,"this":900000}]' end;
    perform pg_temp.act('pm_manager');
    r := pg_temp.ok(submit_pay_app(v_cc, current_date - (100 - i * 30),
           (select jsonb_agg(jsonb_build_object('sov_line', s.id, 'this_period', (l ->> 'this')::numeric, 'stored', coalesce((l ->> 'stored')::numeric, 0)))
            from jsonb_array_elements(lines) l join sov_lines s on s.cc = v_cc and s.line_no = (l ->> 'line')::int)), 'pay application ' || i);
    pa := r ->> 'id';
    update pay_apps set submitted_at = period_to + 4 where id = pa;
    perform pg_temp.act('pm_chief');
    perform pg_temp.ok(certify_pay_app(pa), 'certify ' || pa);
    perform pg_temp.act('pm_director');
    r := pg_temp.ok(approve_pay_app(pa), 'approve ' || pa);
    inv := r ->> 'invoice';
    if i < 3 then   -- the third waits in Accounts Payable
      perform pg_temp.act('bo_ap_manager');
      perform pg_temp.ok(approve_invoice(inv), 'AP approves ' || inv);
      perform pg_temp.act('wo_chief');                -- second approval by a chief (operations)
      perform pg_temp.ok(approve_invoice(inv), 'second approval ' || inv);
      perform pg_temp.act('bo_ap_manager');
      r := pg_temp.ok(create_payment_run(), 'payment run for ' || pa);
      run := r ->> 'id';
      perform pg_temp.act('bo_finance_chief');
      perform pg_temp.ok(release_payment_run(run), 'release ' || run);
    end if;
  end loop;

  -- A/E billing: schematic design complete, design development under way
  perform pg_temp.act('pm_manager');
  r := pg_temp.ok(submit_pay_app(v_ae, current_date - 35, (select jsonb_agg(jsonb_build_object('sov_line', s.id, 'this_period', v.amt))
         from (values (1, 280000), (2, 200000)) v(line, amt) join sov_lines s on s.cc = v_ae and s.line_no = v.line)), 'A/E pay application');
  pa := r ->> 'id';
  perform pg_temp.act('pm_chief');
  perform pg_temp.ok(certify_pay_app(pa), 'certify A/E');
  perform pg_temp.act('pm_director');
  inv := pg_temp.ok(approve_pay_app(pa), 'approve A/E') ->> 'invoice';
  perform pg_temp.act('bo_ap_manager');
  perform pg_temp.ok(approve_invoice(inv), 'AP approves A/E');
  perform pg_temp.act('wo_chief');
  perform pg_temp.ok(approve_invoice(inv), 'second approval A/E');
  perform pg_temp.act('bo_ap_manager');
  run := pg_temp.ok(create_payment_run(), 'A/E payment run') ->> 'id';
  perform pg_temp.act('bo_finance_chief');
  perform pg_temp.ok(release_payment_run(run), 'release A/E run');

  -- RFIs and submittals
  perform pg_temp.act('pm_manager');
  for x in select * from (values
      (1, 'Footing depth at grid C-4', 'Geotech report shows clay at 6 ft. Confirm footing depth at C-4 through C-7.', -20, 'Engineer', true, false, 'Extend footings to 8 ft per S-201 rev 2.', true),
      (2, 'Storm drain conflict with existing water line', 'New 18 in. storm line crosses the 8 in. water main at 3 ft cover. Lower storm or relocate water?', -12, 'Engineer', true, true, 'Lower storm line per revised C-401; see change order.', false),
      (3, 'Corridor flooring transition', 'Detail for LVT to sealed concrete transition at classroom doors?', -6, 'Architect', false, false, null, false),
      (4, 'Door hardware at secure vestibule', 'Confirm access control hardware set for the added vestibule doors.', 4, 'District', false, true, null, false),
      (5, 'Rooftop unit curb heights', 'Mechanical drawings show 14 in. curbs; roofing details show 18 in. Which governs?', 6, 'Architect', false, false, null, false)
    ) v(n, subject, question, due, ball, cost, sched, answer, closed) order by n loop
    r := pg_temp.ok(save_rfi('CP-DEMO1', x.subject, x.question, current_date + x.due, x.ball, v_cc, x.cost, x.sched), 'RFI ' || x.n);
    update rfis set created_at = now() - make_interval(days => 30 - x.n * 4) where id = r ->> 'id';
    if x.answer is not null then perform pg_temp.ok(answer_rfi(r ->> 'id', x.answer, x.closed), 'answer RFI ' || x.n); end if;
  end loop;
  for x in select * from (values (1, '03 30 00', 'Cast-in-place concrete mix designs', 'Approved', null),
                                 (2, '05 12 00', 'Structural steel shop drawings', 'Approved as noted', 'Revise connection at grid D-2 as marked.'),
                                 (3, '07 54 00', 'TPO roofing system and warranty', 'Revise and resubmit', 'Submit 20-year NDL warranty, not 15.'),
                                 (4, '08 71 00', 'Door hardware schedule', null, null),
                                 (5, '23 74 00', 'Packaged rooftop units', null, null),
                                 (6, '09 65 19', 'Luxury vinyl tile', 'Approved', null)) v(n, spec, title, outcome, note) order by n loop
    r := pg_temp.ok(save_submittal('CP-DEMO1', x.spec, x.title, current_date + (x.n * 5 - 12), v_cc), 'submittal ' || x.n);
    if x.outcome is not null then perform pg_temp.ok(review_submittal(r ->> 'id', x.outcome, x.note), 'review submittal ' || x.n); end if;
  end loop;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $$;

commit;
select set_config('k12.org', '', false);
