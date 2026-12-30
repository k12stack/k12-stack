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
-- Mileage in the demo (0133, 0230, 0232). The owner's $0.75 a mile, the default every district starts with; a real district
-- changes it to match its travel policy. The commute setting stays empty, so the phone leaves home-to-base driving out.
update settings set value = '0.75', basis = 'Owner default (Dec 15, 2026): $0.75 a mile. Change it in Settings to match the district''s travel policy.' where key = 'travel_mileage_rate';
update settings set value = '"TRAVEL"' where key = 'travel_mileage_account';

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
  ('d0000000-0000-0000-0000-00000000000d','Demo Project Manager','Project Manager',3,'pm@demo.k12stack.org',true),
  -- The superintendent reads every record (0224, work order 2026-12-10 task 3a)
  ('d0000000-0000-0000-0000-0000000000f5','Demo Superintendent','Superintendent',5,'supt@demo.k12stack.org',true)
on conflict (id) do update set full_name = excluded.full_name, title = excluded.title, level = excluded.level, demo = true;

update org_units set head_person = 'd0000000-0000-0000-0000-000000000002' where id = 'cfo' and head_person is null;
update org_units set head_person = 'd0000000-0000-0000-0000-000000000003' where id = 'coo' and head_person is null;
update org_units set head_person = 'd0000000-0000-0000-0000-0000000000f5' where id = 'supt' and head_person is null;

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

-- Account codes. Synthetic, but every one carries its full state account code: BF-01 (0090) requires the
-- segments on every account_code record, checked by a trigger, so they go in at insert and not in a later patch.
-- Organization 999 and program intent 99 are the undistributed codes; the sub-object is local option code 1.
-- CONTR is object 6249, contracted maintenance and repair (TEA FASRG Version 20, Module 1 FAR Appendices,
-- A.4.6; it was 6299 here, which is a different object). BOND-A and BOND-B were "6xx" placeholders and now
-- carry capital projects funds in the 600 group with function 81, facilities acquisition and construction.
-- RENT is revenue, which is not a cost, so it carries function 00 (see 0090's header).
insert into records (kind, key, name, data, owner_stack) values
  ('account_code','SUP','199-51-6319.00-999 Maintenance supplies (demo)',
   '{"fasrg":{"fund":"199","function":"51","object":"6319","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','HVACP','199-51-6319.01-999 HVAC repair parts (demo)',
   '{"fasrg":{"fund":"199","function":"51","object":"6319","sub":"01","org":"999","pic":"99"}}','finance'),
  ('account_code','CONTR','199-51-6249.00-999 Contracted maintenance (demo)',
   '{"fasrg":{"fund":"199","function":"51","object":"6249","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','CUST','199-51-6319.02-999 Custodial supplies (demo)',
   '{"fasrg":{"fund":"199","function":"51","object":"6319","sub":"02","org":"999","pic":"99"}}','finance'),
  ('account_code','UTIL','199-51-6259.00-999 Utilities, electricity (demo)',
   '{"fasrg":{"fund":"199","function":"51","object":"6259","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','INSTR','199-11-6399.00-999 Instructional supplies (demo)',
   '{"fasrg":{"fund":"199","function":"11","object":"6399","sub":"00","org":"999","pic":"99"}}','finance'),
  -- Staff travel, which mileage tracked on the iPhone app is charged to in the demo (0230). Object 6411, as the travel
  -- test account in stacks/finance/tests uses it; function 41, general administration.
  ('account_code','TRAVEL','199-41-6411.00-999 Staff travel and mileage (demo)',
   '{"fasrg":{"fund":"199","function":"41","object":"6411","sub":"00","org":"999","pic":"99"}}','finance'),
  -- Revenue objects as the state names them (TEA FASRG Version 20, Module 1 FAR Appendices, A.4.5 and A.4.7; read
  -- 2026-12-01): 5743 Rent, 5744 revenue from foundations and gifts, 5749 other local revenue, 7911 issuance of bonds.
  ('account_code','RENT','199-00-5743.00-999 Facility rental revenue (demo)',
   '{"fasrg":{"fund":"199","function":"00","object":"5743","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','GIFTS','199-00-5744.00-999 Foundations and gifts (demo)',
   '{"fasrg":{"fund":"199","function":"00","object":"5744","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','BONDP','616-00-7911.00-999 Issuance of bonds (demo)',
   '{"fasrg":{"fund":"616","function":"00","object":"7911","sub":"00","org":"999","pic":"99"}}','finance'),
  -- BF-21. Money arriving needs somewhere to land. A vendor refund goes back to the account it was paid from,
  -- which has to be an account with real spending on it (0105 refuses a refund larger than the spending), so the
  -- demo refund below reduces HVAC repair parts -- where the demo's own invoices put 2,500.00.
  ('account_code','LOCAL','199-00-5749.00-999 Local revenue, other (demo)',
   '{"fasrg":{"fund":"199","function":"00","object":"5749","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','BOND-A','616-81-6629.00-999 Bond Proposition A (demo)',
   '{"fasrg":{"fund":"616","function":"81","object":"6629","sub":"00","org":"999","pic":"99"}}','finance'),
  ('account_code','BOND-B','617-81-6629.00-999 Bond Proposition B (demo)',
   '{"fasrg":{"fund":"617","function":"81","object":"6629","sub":"00","org":"999","pic":"99"}}','finance')
on conflict (org_id, kind, key) do nothing;

-- (The segments used to be patched on here, after the insert. They are in the insert above now, because BF-01's
-- guard refuses an account_code row that arrives without them. TECH is created in demo_it.sql with its own.)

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
-- How each is paid (BF-09). Coastal takes ACH and wants remittance by email; everyone else is paid by check.
update vendor_profiles set payment_method = 'ach', remittance_email = 'ap@coastalhvac.example'
 where vendor = (select id from records where kind = 'vendor' and key = 'V-COASTAL') and payment_method = 'check';
-- Vendor paperwork (BF-11). The demo district requires a W-9 and a current insurance certificate. Most vendors have
-- both. Brightline's certificate expired three weeks ago, and Lone Star and a few others never sent one, so they show
-- as gaps. The buyer recorded each certificate and the purchasing manager verified it. Payments are not held for a
-- gap: that is the district's choice and it is off.
do $$ begin
  if to_regclass('public.vendor_compliance') is null then return; end if;
  update settings set value = '["w9", "insurance"]' where key = 'vendor_compliance_required' and org_id = current_org() and value = '[]';
  insert into vendor_compliance (vendor, kind, status, expires, note, recorded_by, recorded_at, verified_by, verified_at)
  select r.id, 'insurance', 'On file', current_date + x.days, x.note, 'd0000000-0000-0000-0000-00000000000b', now() - interval '60 days',
         'd0000000-0000-0000-0000-000000000005', now() - interval '59 days'
    from records r join (values ('V-COASTAL', 200, 'General liability $1M, auto $1M'), ('V-BUILDCO', 320, 'General liability $5M, builder''s risk'),
                                ('V-BRIGHT', -21, 'General liability $1M'), ('V-CLEANCO', 90, 'General liability $1M'),
                                ('V-ARCH', 150, 'Professional liability $2M'), ('V-POWER', 365, 'Utility, certificate on file')) x(k, days, note)
      on r.kind = 'vendor' and r.key = x.k and r.org_id = current_org()
  on conflict (org_id, vendor, kind) do nothing;
  update vendor_compliance c set tax_id_last4 = x.l4, tax_classification = x.tc
    from records r, (values ('V-COASTAL', '4417', 'Corporation'), ('V-BUILDCO', '0932', 'Corporation'), ('V-ARCH', '7751', 'Partnership')) x(k, l4, tc)
   where c.vendor = r.id and r.key = x.k and r.kind = 'vendor' and c.kind = 'w9' and c.org_id = current_org() and c.tax_id_last4 is null;
end $$;
-- Vendor bank details (BF-10a). Coastal's ACH account was entered by the buyer and verified by the purchasing
-- manager by phone. Prairie Roofing emailed new bank details yesterday; nobody has called them yet, so its payments
-- are held. Last four digits only.
do $$ begin
  if to_regclass('public.vendor_bank_details') is null then return; end if;
  insert into vendor_bank_details (vendor, bank_name, account_type, last4, status, note, entered_by, entered_at, verified_by, verified_at, how_confirmed)
  select r.id, x.bank, 'checking', x.l4, x.st, x.note, 'd0000000-0000-0000-0000-00000000000b', now() - x.age,
         case when x.st = 'Verified' then 'd0000000-0000-0000-0000-000000000005'::uuid end,
         case when x.st = 'Verified' then now() - x.age + interval '1 day' end,
         case when x.st = 'Verified' then 'Called the accounts receivable number in the vendor file and confirmed with their controller.' end
    from records r join (values ('V-COASTAL', 'Gulf Coast State Bank', '7731', 'Verified', 'From the vendor''s signed ACH form', interval '90 days'),
                                ('V-ROOF', 'Lone Prairie Credit Union', '5520', 'Entered', 'Emailed by the vendor: new bank, please update', interval '1 day')) x(k, bank, l4, st, note, age)
      on r.kind = 'vendor' and r.key = x.k and r.org_id = current_org()
   where not exists (select 1 from vendor_bank_details b where b.vendor = r.id);
  update vendor_profiles set payment_hold = 'Bank details changed and not yet verified by a second person.', payment_hold_at = now() - interval '1 day'
   where vendor = (select id from records where kind = 'vendor' and key = 'V-ROOF' and org_id = current_org()) and payment_hold is null;
end $$;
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

-- A weekly custodial walkthrough, so "how clean are our campuses" has walkthroughs to read (0228)
insert into inspection_templates (id, name, category, frequency_days, basis, items) values
 ('custodial_walkthrough', 'Custodial walkthrough', 'Custodial', 7, 'District custodial standard: a weekly walkthrough of each campus.',
  '[{"id":"cu1","label":"Restrooms clean, stocked and odor-free","type":"pass_fail"},{"id":"cu2","label":"Classroom floors swept and trash emptied","type":"pass_fail"},{"id":"cu3","label":"Hallways and entrances clear and clean","type":"pass_fail"},{"id":"cu4","label":"Cafeteria tables and floor cleaned after service","type":"pass_fail"},{"id":"cu5","label":"No spills, pests or damage left unreported","type":"pass_fail"}]')
on conflict do nothing;

insert into inspection_points (template, location, area)
select x.t, l.id, x.area from (values
  ('custodial_walkthrough','RBE','Whole campus'), ('custodial_walkthrough','LMS','Whole campus'), ('custodial_walkthrough','FHS','Whole campus'),
  ('custodial_walkthrough','CCE','Whole campus'),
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
  'wo_director','wo_tech','wo_chief','fr_director','fr_coordinator','fr_renter','pm_director','pm_manager','pm_chief',
  'supt_business_office','supt_work_orders','supt_facility_rentals','supt_projects','supt_hr','supt_technology','supt_campus','supt_student_records','su
  pt_communications','supt_learning','supt_energy','supt_governance','supt_public_information','supt_planning_funding','supt_elevate','supt_transportation','supt_safety');
insert into demo_personas (key, stack, role_label, is_default, label, description, person, renter_org, sort) values
  ('core','core','System Architect',true,'Core Stack','Accounts, org chart, departments to chiefs, job titles, approval paths, settings, bulk import','d0000000-0000-0000-0000-000000000001',null,1),
  ('bo_ap_manager','business_office','AP Manager',true,'Business and Finance Stack','Approves invoices and builds payment runs','d0000000-0000-0000-0000-000000000004',null,10),
  ('bo_ap_clerk','business_office','AP Clerk',false,'Business and Finance Stack','Enters and codes invoices','d0000000-0000-0000-0000-00000000000a',null,11),
  ('bo_finance_chief','business_office','Finance chief',false,'Business and Finance Stack','Second approvals, payment release, budgets','d0000000-0000-0000-0000-000000000002',null,12),
  ('pur_manager','business_office','Purchasing Manager',false,'Business and Finance Stack','Contracts, vendors and inventory','d0000000-0000-0000-0000-000000000005',null,20),
  ('pur_buyer','business_office','Buyer',false,'Business and Finance Stack','Vendors, contracts and stock','d0000000-0000-0000-0000-00000000000b',null,21),
  ('pur_requester','business_office','Campus requester',false,'Business and Finance Stack','Requests purchases and receives goods','d0000000-0000-0000-0000-000000000009',null,22),
  ('wo_director','work_orders','Director of Maintenance',true,'Work Order Stack','Dispatch, approvals, PM and campus health','d0000000-0000-0000-0000-000000000006',null,30),
  ('wo_tech','work_orders','HVAC Technician',false,'Work Order Stack','Works orders, issues parts, records inspections','d0000000-0000-0000-0000-000000000009',null,31),
  ('wo_chief','work_orders','Operations chief',false,'Work Order Stack','Oversight across Maintenance, Rentals and Construction','d0000000-0000-0000-0000-000000000003',null,32),
  ('fr_director','facility_rentals','Director of Facility Rentals',true,'Facility Rental Stack','Approvals, fee waivers, venues and rates','d0000000-0000-0000-0000-000000000007',null,40),
  ('fr_coordinator','facility_rentals','Rentals Coordinator',false,'Facility Rental Stack','Bookings, insurance checks, payments','d0000000-0000-0000-0000-00000000000c',null,41),
  ('fr_renter','facility_rentals','Outside renter',false,'Facility Rental Stack','A community group booking a gym',null,'d0000000-0000-0000-0000-0000000000a1',42),
  ('pm_director','projects','Director of Construction',true,'Project Management Stack','Bond program, budgets, transfers, commitments','d0000000-0000-0000-0000-000000000008',null,50),
  ('pm_manager','projects','Project Manager',false,'Project Management Stack','Project budgets, requisitions and commitments','d0000000-0000-0000-0000-00000000000d',null,51),
  ('pm_chief','projects','Operations chief',false,'Project Management Stack','Program oversight','d0000000-0000-0000-0000-000000000003',null,52),
  -- One superintendent, shown under every stack so the same person keeps their seat when they move between stacks
  ('supt_business_office','business_office','Superintendent',false,'Business and Finance Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,900),
  ('supt_work_orders','work_orders','Superintendent',false,'Work Order Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,901),
  ('supt_facility_rentals','facility_rentals','Superintendent',false,'Facility Rental Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,902),
  ('supt_projects','projects','Superintendent',false,'Project Management Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,903),
  ('supt_hr','hr','Superintendent',false,'Human Resource Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,904),
  ('supt_technology','technology','Superintendent',false,'Information Technology Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,905),
  ('supt_campus','campus','Superintendent',false,'Employee Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,906),
  ('supt_student_records','student_records','Superintendent',false,'Student Records Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,907),
  ('supt_communications','communications','Superintendent',false,'Communications Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,908),
  ('supt_learning','learning','Superintendent',false,'Teaching and Learning Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,909),
  ('supt_energy','energy','Superintendent',false,'Energy Management Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,910),
  ('supt_governance','governance','Superintendent',false,'Board and Governance Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,911),
  ('supt_public_information','public_information','Superintendent',false,'Public Information Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,912),
  ('supt_planning_funding','planning_funding','Superintendent',false,'Planning and Funding Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,913),
  ('supt_elevate','elevate','Superintendent',false,'Elevate Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,914),
  ('supt_transportation','transportation','Superintendent',false,'Transportation Stack','Reads every record: a short menu, with every screen one step away under All screens','d0000000-0000-0000-0000-0000000000f5',null,915),
  ('supt_safety','safety','Superintendent',false,'Safety and Security Stack','Reads every record, and each read is written down','d0000000-0000-0000-0000-0000000000f5',null,916)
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
  if exists (select 1 from requisitions where org_id = current_org() and title like '%(demo)') then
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
    if x.template = 'custodial_walkthrough' then
      -- The walkthrough a month ago passed everywhere; this week Lakeview's restrooms did not
      perform pg_temp.ok(record_inspection(x.id, r, 'Weekly walkthrough (demo)'), 'walkthrough ' || x.area);
      update inspections set performed_at = now() - interval '30 days' where point = x.id;
      if (select l.key from inspection_points p join records l on l.id = p.location where p.id = x.id) = 'LMS' then r := r || '{"cu1":"fail"}'; end if;
    end if;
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
  if exists (select 1 from construction_contracts where org_id = current_org()) then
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


-- ===========================================================================
-- Part 4. Human Resource Stack (migration 0016): the CHRO and HR staff, work calendars and pay dates, positions,
-- employees, pay rates (with a mid-year hire whose pay is annualized), about 40 credentials (some active, some expiring,
-- some expired), clearances and onboarding. Synthetic people only. Runs once.
-- ===========================================================================
set local role k12_app;

do $$
begin
if not exists (select 1 from pg_tables where tablename = 'hr_employees') then
  raise notice 'Run migration 0016 first; skipping Part 4.';
  return;
end if;

-- The department under the CHRO, and the module behind it
insert into org_units (id, name, kind, reports_to) values ('human_resources', 'Human Resources', 'department', 'chro') on conflict do nothing;
insert into department_stacks values ('human_resources', 'people') on conflict do nothing;
insert into org_stacks (org_id, stack_id) values (current_org(), 'people') on conflict do nothing;

-- HR demo logins (demo = true) and synthetic employees (no logins)
insert into people (id, full_name, title, level, email, employee_id, demo) values
  ('d0000000-0000-0000-0000-00000000000e', 'Demo HR Chief', 'Chief Human Resources Officer', 4, 'chro@demo.k12stack.org', 'DEMO-0014', true),
  ('d0000000-0000-0000-0000-00000000000f', 'Demo HR Director', 'Director of Human Resources', 3, 'hr@demo.k12stack.org', 'DEMO-0015', true),
  ('d0000000-0000-0000-0000-000000000010', 'Demo HR Specialist', 'HR Specialist', 2, 'hrspec@demo.k12stack.org', 'DEMO-0016', true),
  ('d0000000-0000-0000-0000-000000000011', 'Demo HR Clerk', 'HR Clerk', 2, 'hrclerk@demo.k12stack.org', 'DEMO-0017', true),
  ('d0000000-0000-0000-0000-000000000012', 'Demo Teacher', 'Teacher, Grade 3', 1, 'teacher@demo.k12stack.org', 'DEMO-0018', true)
on conflict (id) do update set full_name = excluded.full_name, title = excluded.title, level = excluded.level,
  employee_id = excluded.employee_id, demo = true;

insert into people (id, full_name, title, level, employee_id)
select ('d1000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid, nm, ttl, lvl, 'DEMO-' || (1100 + n)
from (values (1, 'Maya Ellison (synthetic)', 'Principal, Riverbend Elementary', 3), (2, 'Marcus Webb (synthetic)', 'Principal, Lakeview Middle', 3),
  (3, 'Renee Castillo (synthetic)', 'Principal, Founders High', 3), (4, 'Jordan Patel (synthetic)', 'Teacher, Grade 4', 1),
  (5, 'Lena Ortiz (synthetic)', 'Teacher, Kindergarten', 1), (6, 'Sam Rivera (synthetic)', 'Teacher, Special Education', 1),
  (7, 'Grace Kim (synthetic)', 'Teacher, Math 7', 1), (8, 'Omar Haddad (synthetic)', 'Teacher, Science 8', 1),
  (9, 'Priya Nair (synthetic)', 'Teacher, English 6', 1), (10, 'Tyrell Brooks (synthetic)', 'Teacher and Coach, PE', 1),
  (11, 'Elena Vasquez (synthetic)', 'Teacher, Math 8', 1), (12, 'Hannah Lee (synthetic)', 'Teacher, Biology', 1),
  (13, 'David Chen (synthetic)', 'Teacher, U.S. History', 1), (14, 'Aaron Fisher (synthetic)', 'Teacher, Chemistry', 1),
  (15, 'Rosa Mendez (synthetic)', 'Lead Custodian', 1)) v(n, nm, ttl, lvl)
on conflict (id) do update set full_name = excluded.full_name, title = excluded.title;

update org_units set head_person = 'd0000000-0000-0000-0000-00000000000e' where id = 'chro' and head_person is null;
update org_units set head_person = 'd0000000-0000-0000-0000-00000000000f' where id = 'human_resources' and head_person is null;
insert into role_assignments (person_id, department_id, role, supervisor, starts)
select v.p::uuid, 'human_resources', v.r, v.s::uuid, least(current_date, coalesce((select seeded_at::date from organizations where id = current_org()), current_date))
from (values ('d0000000-0000-0000-0000-00000000000f', 'Director', 'd0000000-0000-0000-0000-00000000000e'),
  ('d0000000-0000-0000-0000-000000000010', 'Specialist', 'd0000000-0000-0000-0000-00000000000f'),
  ('d0000000-0000-0000-0000-000000000011', 'Clerk', 'd0000000-0000-0000-0000-00000000000f')) v(p, r, s)
on conflict (person_id, department_id) do update set starts = least(role_assignments.starts, excluded.starts);

-- Salary accounts. Synthetic, with their segments: BF-01 (0090) requires them on every account_code record.
-- Teacher salaries carry program intent 11, basic education services; the others are undistributed (99).
insert into records (kind, key, name, data, owner_stack) values
  ('account_code', 'SAL-TCH', '199-11-6119.00-999 Teacher salaries (demo)',
   '{"fasrg":{"fund":"199","function":"11","object":"6119","sub":"00","org":"999","pic":"11"}}', 'finance'),
  ('account_code', 'SAL-ADM', '199-23-6119.00-999 Campus administration salaries (demo)',
   '{"fasrg":{"fund":"199","function":"23","object":"6119","sub":"00","org":"999","pic":"99"}}', 'finance'),
  ('account_code', 'SAL-CO', '199-41-6129.00-999 Central office salaries (demo)',
   '{"fasrg":{"fund":"199","function":"41","object":"6129","sub":"00","org":"999","pic":"99"}}', 'finance'),
  ('account_code', 'SAL-AUX', '199-51-6129.00-999 Custodial wages (demo)',
   '{"fasrg":{"fund":"199","function":"51","object":"6129","sub":"00","org":"999","pic":"99"}}', 'finance')
on conflict (org_id, kind, key) do nothing;

-- The credential catalog (a starting template a district edits)
insert into credential_types (id, name, kind, renew_years, cpe_hours, basis) values
  ('SBEC-CLASS', 'Standard Classroom Teacher certificate', 'Certificate', 5, 150, 'TEC 21.003; 19 TAC ch. 232'),
  ('SBEC-SPED', 'Special Education certificate', 'Certificate', 5, 150, 'TEC 21.003; 19 TAC ch. 232'),
  ('SBEC-PRIN', 'Standard Principal certificate', 'Certificate', 5, 200, 'TEC 21.003; 19 TAC ch. 232'),
  ('CPR', 'CPR and first aid', 'Training', 2, null, 'District practice for coaches and nurses'),
  ('COMPLIANCE', 'Annual compliance training', 'Training', 1, null, 'District practice'),
  ('HR-CERT', 'Professional HR certification', 'Certificate', 3, 60, 'District job description')
on conflict do nothing;

insert into onboarding_templates (id, name, items) values ('new_hire', 'New hire', '[
  {"key": "clearance", "label": "Fingerprint clearance on file (TEC 22.0833)", "owner": "hr", "days": -1},
  {"key": "registry", "label": "Do Not Hire Registry checked (TEC 22A.151)", "owner": "hr", "days": -1},
  {"key": "credential", "label": "Certificate or license verified (TEC 21.003)", "owner": "hr", "days": 0},
  {"key": "i9", "label": "Form I-9 completed within three business days (8 U.S.C. 1324a)", "owner": "hr", "days": 3},
  {"key": "accounts", "label": "Accounts requested from Technology", "owner": "hr", "days": 0},
  {"key": "trs", "label": "TRS membership reported", "owner": "hr", "days": 10},
  {"key": "handbook", "label": "Read and acknowledge the employee handbook", "owner": "employee", "days": 5},
  {"key": "benefits", "label": "Choose benefits (within 30 days of starting)", "owner": "employee", "days": 30}]')
on conflict do nothing;

-- Demo logins for the Human Resource Stack
insert into demo_personas (key, stack, role_label, is_default, label, description, person, renter_org, sort) values
  ('hr_director', 'hr', 'Director of Human Resources', true, 'Human Resource Stack', 'Positions, hiring, calendars, pay approvals', 'd0000000-0000-0000-0000-00000000000f', null, 60),
  ('hr_specialist', 'hr', 'HR Specialist', false, 'Human Resource Stack', 'Pay rates, clearances, credential verification', 'd0000000-0000-0000-0000-000000000010', null, 61),
  ('hr_clerk', 'hr', 'HR Clerk', false, 'Human Resource Stack', 'Enters credentials and checks off onboarding', 'd0000000-0000-0000-0000-000000000011', null, 62),
  ('hr_chief', 'hr', 'HR chief', false, 'Human Resource Stack', 'Oversight of Human Resources', 'd0000000-0000-0000-0000-00000000000e', null, 63),
  ('hr_employee', 'hr', 'Employee (teacher)', false, 'Human Resource Stack', 'An employee''s own view: calendar, paydays, pay explainer, credentials', 'd0000000-0000-0000-0000-000000000012', null, 64)
on conflict (key) do update set stack = excluded.stack, role_label = excluded.role_label, is_default = excluded.is_default,
  label = excluded.label, description = excluded.description, person = excluded.person, renter_org = excluded.renter_org, sort = excluded.sort;
end $$;

reset role;

do $$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  chro constant uuid := 'd0000000-0000-0000-0000-00000000000e';
  dir constant uuid := 'd0000000-0000-0000-0000-00000000000f';
  spec constant uuid := 'd0000000-0000-0000-0000-000000000010';
  clerk constant uuid := 'd0000000-0000-0000-0000-000000000011';
  tch constant uuid := 'd0000000-0000-0000-0000-000000000012';
  today date := least(current_date, coalesce((select seeded_at::date from organizations where id = current_org()), current_date)); -- sandboxes shift dates forward from here
  sy int := extract(year from least(current_date, coalesce((select seeded_at::date from organizations where id = current_org()), current_date)) - interval '7 months')::int;
  sy_label text; hol date[]; hol12 date[]; t_first date; t_last date; a_first date; a_last date; y_first date; y_last date;
  thx date; late_start date; soon_start date; x record; r jsonb; p uuid; enterer uuid; approver uuid;
  E constant text := 'd1000000-0000-0000-0000-0000000000';
begin
  if not exists (select 1 from pg_tables where tablename = 'hr_employees') then return; end if;
  if exists (select 1 from hr_employees where org_id = current_org()) then -- this district only (sandboxes have their own copies)
    raise notice 'Human Resource demo already loaded; skipping Part 4.';
    return;
  end if;
  sy_label := sy || '-' || (sy + 1);

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'hr_director') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- Work calendars (dates relative to today's school year) ----------
  thx := make_date(sy, 11, 1) + ((4 - extract(isodow from make_date(sy, 11, 1))::int + 7) % 7) + 21; -- Thanksgiving
  hol := array(select d::date from (
      select make_date(sy, 9, 1) + ((8 - extract(isodow from make_date(sy, 9, 1))::int) % 7) as d                      -- Labor Day
      union all select generate_series(thx - 3, thx + 1, interval '1 day')::date                                        -- Thanksgiving week
      union all select generate_series(make_date(sy, 12, 21), make_date(sy + 1, 1, 2), interval '1 day')::date          -- Winter break
      union all select make_date(sy + 1, 1, 1) + ((8 - extract(isodow from make_date(sy + 1, 1, 1))::int) % 7) + 14     -- MLK Day
      union all select generate_series(make_date(sy + 1, 3, 1) + ((8 - extract(isodow from make_date(sy + 1, 3, 1))::int) % 7) + 7,
                                       make_date(sy + 1, 3, 1) + ((8 - extract(isodow from make_date(sy + 1, 3, 1))::int) % 7) + 11, interval '1 day')::date -- Spring break
      union all select make_date(sy + 1, 5, 31) - ((extract(isodow from make_date(sy + 1, 5, 31))::int + 6) % 7)        -- Memorial Day
    ) h);
  hol12 := array(select d from unnest(hol) d where d not between make_date(sy + 1, 3, 1) and make_date(sy + 1, 3, 31)) || make_date(sy, 7, 4);

  t_first := make_date(sy, 8, 10) + ((8 - extract(isodow from make_date(sy, 8, 10))::int) % 7);
  select d::date into t_last from generate_series(t_first, t_first + 400, interval '1 day') d
  where extract(isodow from d) < 6 and d::date <> all (hol) order by d offset 186 limit 1;
  a_first := make_date(sy, 7, 1) + ((8 - extract(isodow from make_date(sy, 7, 1))::int) % 7);
  select d::date into a_last from generate_series(a_first, a_first + 400, interval '1 day') d
  where extract(isodow from d) < 6 and d::date <> all (hol12) order by d offset 225 limit 1;
  y_first := make_date(sy, 7, 1);
  select d::date into y_last from generate_series(y_first, y_first + 400, interval '1 day') d
  where extract(isodow from d) < 6 order by d offset 259 limit 1;

  perform pg_temp.ok(save_work_calendar('187SEP', sy_label, 'Teachers, 187 days', t_first, t_last, hol, make_date(sy, 9, 15)), 'calendar 187SEP');
  perform pg_temp.ok(save_work_calendar('226JUL', sy_label, 'Campus administrators, 226 days', a_first, a_last, hol12, make_date(sy, 7, 15)), 'calendar 226JUL');
  perform pg_temp.ok(save_work_calendar('260JUL', sy_label, '12-month staff, 260 days (holidays paid)', y_first, y_last, '{}', make_date(sy, 7, 15)), 'calendar 260JUL');

  -- ---------- Positions ----------
  for x in select * from (values
    (1, 'C-CHRO-001', 'Chief Human Resources Officer', null, 'chro', '260JUL', 'SAL-CO', null, 'Executive', null),
    (2, 'H-HR-001', 'Director of Human Resources', null, 'human_resources', '260JUL', 'SAL-CO', 'HR-CERT', 'Admin 5', 'C-CHRO-001'),
    (3, 'H-HR-002', 'HR Specialist', null, 'human_resources', '260JUL', 'SAL-CO', null, 'Admin 2', 'H-HR-001'),
    (4, 'H-HR-003', 'HR Clerk', null, 'human_resources', '260JUL', 'SAL-CO', null, 'Clerical 3', 'H-HR-001'),
    (5, 'P-RBE-001', 'Principal, Riverbend Elementary', 'RBE', null, '226JUL', 'SAL-ADM', 'SBEC-PRIN', 'Admin 6', null),
    (6, 'P-LMS-001', 'Principal, Lakeview Middle', 'LMS', null, '226JUL', 'SAL-ADM', 'SBEC-PRIN', 'Admin 6', null),
    (7, 'P-FHS-001', 'Principal, Founders High', 'FHS', null, '226JUL', 'SAL-ADM', 'SBEC-PRIN', 'Admin 7', null),
    (8, 'T-RBE-101', 'Teacher, Grade 3', 'RBE', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-RBE-001'),
    (9, 'T-RBE-102', 'Teacher, Grade 4', 'RBE', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-RBE-001'),
    (10, 'T-RBE-103', 'Teacher, Kindergarten', 'RBE', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-RBE-001'),
    (11, 'T-RBE-104', 'Teacher, Special Education', 'RBE', null, '187SEP', 'SAL-TCH', 'SBEC-SPED', 'Teacher scale', 'P-RBE-001'),
    (12, 'T-RBE-105', 'Teacher, Grade 5', 'RBE', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-RBE-001'),
    (13, 'T-LMS-201', 'Teacher, Math 7', 'LMS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-LMS-001'),
    (14, 'T-LMS-202', 'Teacher, Science 8', 'LMS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-LMS-001'),
    (15, 'T-LMS-203', 'Teacher, English 6', 'LMS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-LMS-001'),
    (16, 'T-LMS-204', 'Teacher and Coach, PE', 'LMS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale + coaching', 'P-LMS-001'),
    (17, 'T-LMS-205', 'Teacher, Math 8', 'LMS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-LMS-001'),
    (18, 'T-FHS-301', 'Teacher, Biology', 'FHS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-FHS-001'),
    (19, 'T-FHS-302', 'Teacher, U.S. History', 'FHS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-FHS-001'),
    (20, 'T-FHS-303', 'Teacher, Algebra I', 'FHS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-FHS-001'),
    (21, 'T-FHS-304', 'Teacher, Chemistry', 'FHS', null, '187SEP', 'SAL-TCH', 'SBEC-CLASS', 'Teacher scale', 'P-FHS-001'),
    (22, 'X-RBE-001', 'Lead Custodian, Riverbend', 'RBE', null, '260JUL', 'SAL-AUX', null, 'Auxiliary 3', 'P-RBE-001')
  ) v(n, code, title, campus, dept, cal, acct, cred, grade, boss) order by n loop
    perform pg_temp.ok(save_position(x.code, x.title, x.campus, x.dept, x.cal, 1, x.acct, x.cred, x.grade, null, x.boss), 'position ' || x.code);
  end loop;
  -- What each teaching position teaches, so a missing certificate can be ruled on (TEC 21.0032)
  update positions set grade_band = case when code like 'T-RBE-%' then 'K-5' when code like 'T-LMS-%' then '6-8' else '9-12' end,
    subject_area = case when code = 'T-RBE-104' or title like '%PE%' then 'Other' when code like 'T-RBE-%' then 'Elementary, all subjects'
      when title like '%Math%' or title like '%Algebra%' then 'Mathematics' when title like '%English%' then 'Reading and language arts'
      when title like '%History%' then 'Social studies' else 'Science' end
   where org_id = current_org() and code like 'T-%';

  -- ---------- Staff who were here before the system: employment, positions held, clearance on file ----------
  for x in select * from (values
    (chro, 'C-CHRO-001', 2200), (dir, 'H-HR-001', 1900), (spec, 'H-HR-002', 1100), (clerk, 'H-HR-003', 500),
    ((E || '01')::uuid, 'P-RBE-001', 2400), ((E || '02')::uuid, 'P-LMS-001', 1500), ((E || '03')::uuid, 'P-FHS-001', 3100),
    ((E || '04')::uuid, 'T-RBE-102', 1300), ((E || '05')::uuid, 'T-RBE-103', 2900), ((E || '06')::uuid, 'T-RBE-104', 800),
    ((E || '07')::uuid, 'T-LMS-201', 1700), ((E || '08')::uuid, 'T-LMS-202', 600), ((E || '09')::uuid, 'T-LMS-203', 2100),
    ((E || '10')::uuid, 'T-LMS-204', 1000), ((E || '12')::uuid, 'T-FHS-301', 450), ((E || '13')::uuid, 'T-FHS-302', 3600),
    ((E || '14')::uuid, 'T-FHS-304', 120), ((E || '15')::uuid, 'X-RBE-001', 2600)
  ) v(person, code, days_ago) loop
    insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, created_by)
    values (x.person, today - x.days_ago, 'Full time', case when x.code in ('X-RBE-001', 'H-HR-003') then 'Hourly' else 'Salaried' end,
      case when x.code in ('X-RBE-001', 'H-HR-003', 'H-HR-002') then 'Nonexempt' else 'Exempt' end, dir);
    insert into position_assignments (position, person, starts, created_by)
    select id, x.person, today - x.days_ago, dir from positions where code = x.code and org_id = current_org();
    update positions set status = 'Filled' where code = x.code and org_id = current_org();
    insert into background_checks (person, kind, checked_on, result, entered_by)
    values (x.person, 'Fingerprint (FAST)', today - x.days_ago - 14, 'Cleared', spec);
    insert into registry_checks (person, checked_on, result, entered_by) values (x.person, today - x.days_ago - 14, 'Not listed', spec);
  end loop;

  -- ---------- Contracts on file for the staff who were here before (the newer hires have none recorded yet) ----------
  insert into employment_contracts (person, contract_type, starts, ends, board_date, board_action, entered_by)
  select pa.person, case when t.sbec then case when pa.starts < today - 1800 then 'Continuing' else 'Term' end else 'At-will' end,
    case when t.sbec then least(greatest(pa.starts, t_first - 45), today) else pa.starts end,
    case when t.sbec and pa.starts >= today - 1800 then t_last + 30 end,
    case when t.sbec then least(t_first - 75, today) end, case when t.sbec then 'Board action (demo): contracts for the school year' end, dir
  from position_assignments pa join positions p on p.id = pa.position
  left join credential_types t on t.org_id = p.org_id and t.id = p.credential_type
  where pa.org_id = current_org() and pa.ends is null and pa.person <> dir;

  -- ---------- A mid-year hire (the demo teacher, already started) and one starting soon ----------
  late_start := greatest(t_first + 60, today - 21);
  if late_start > t_last - 30 then late_start := t_first + 60; end if;
  select min(day) into late_start from calendar_workdays w join work_calendars c on c.id = w.calendar
  where c.code = '187SEP' and c.school_year = sy_label and c.org_id = current_org() and w.day >= late_start;
  soon_start := least(today + 21, t_last - 20);
  select min(day) into soon_start from calendar_workdays w join work_calendars c on c.id = w.calendar
  where c.code = '187SEP' and c.school_year = sy_label and c.org_id = current_org() and w.day >= soon_start;

  perform pg_temp.act('hr_specialist');
  perform pg_temp.ok(record_background_check(tch, least(late_start - 10, today), 'Cleared'), 'clearance, demo teacher');
  perform pg_temp.ok(record_background_check((E || '11')::uuid, today - 3, 'Cleared'), 'clearance, upcoming hire');
  perform pg_temp.ok(record_registry_check(tch, least(late_start - 10, today), 'Not listed'), 'registry check, demo teacher');
  perform pg_temp.ok(record_registry_check((E || '11')::uuid, today - 3, 'Not listed'), 'registry check, upcoming hire');
  perform pg_temp.act('hr_clerk');
  perform pg_temp.ok(save_credential(tch, 'SBEC-CLASS', '3100448', late_start - 400, late_start - 400 + 1826), 'credential, demo teacher');
  perform pg_temp.act('hr_director');
  perform pg_temp.ok(hire_employee(tch, 'T-RBE-101', late_start), 'hire demo teacher');
  perform pg_temp.ok(hire_employee((E || '11')::uuid, 'T-LMS-205', soon_start), 'hire upcoming teacher');
  -- Technology hears of the upcoming hire (0355). Its ticket keeps a number of its own, so the help desk's sample tickets keep theirs
  if exists (select 1 from information_schema.columns where table_name = 'it_tickets' and column_name = 'about')
     and (select count(*) from it_tickets) = 1 and not exists (select 1 from it_tickets where id = 'IT-900') then
    update notifications set body = replace(body, t.id, 'IT-900') from it_tickets t where topic = 'technology.account_work' and t.about = (E || '11')::uuid;
    update it_tickets set id = 'IT-900' where about = (E || '11')::uuid and about_what = 'Starting';
    if found then perform setval('it_seq', 1000, true); end if;
  end if;

  -- ---------- Pay rates: the Specialist enters, the Director approves (never their own) ----------
  for x in select * from (values
    (chro, '260JUL', 168000::numeric, null::numeric, 'Executive contract (board approved)'),
    (dir, '260JUL', 104500, null, 'Administrative pay scale, grade 5'),
    (spec, '260JUL', 58200, null, 'Administrative pay scale, grade 2'),
    (clerk, '260JUL', null, 19.25, 'Clerical pay scale, grade 3'),
    ((E || '01')::uuid, '226JUL', 108900, null, 'Administrative pay scale, grade 6'),
    ((E || '02')::uuid, '226JUL', 112400, null, 'Administrative pay scale, grade 6'),
    ((E || '03')::uuid, '226JUL', 121750, null, 'Administrative pay scale, grade 7'),
    ((E || '04')::uuid, '187SEP', 63850, null, 'Teacher pay scale, step 4'),
    ((E || '05')::uuid, '187SEP', 71200, null, 'Teacher pay scale, step 11'),
    ((E || '06')::uuid, '187SEP', 66400, null, 'Teacher pay scale, step 2, plus special education stipend'),
    ((E || '07')::uuid, '187SEP', 67900, null, 'Teacher pay scale, step 7'),
    ((E || '08')::uuid, '187SEP', 62500, null, 'Teacher pay scale, step 1'),
    ((E || '09')::uuid, '187SEP', 69300, null, 'Teacher pay scale, step 9'),
    ((E || '10')::uuid, '187SEP', 70800, null, 'Teacher pay scale, step 3, plus coaching supplement'),
    ((E || '13')::uuid, '187SEP', 76100, null, 'Teacher pay scale, step 18'),
    ((E || '14')::uuid, '187SEP', 62500, null, 'Teacher pay scale, step 1'),
    ((E || '15')::uuid, '260JUL', null, 17.50, 'Auxiliary pay scale, grade 3'),
    (tch, '187SEP', 64200, null, 'Teacher pay scale, step 5'),
    ((E || '11')::uuid, '187SEP', 65100, null, 'Teacher pay scale, step 6'),
    ((E || '12')::uuid, '187SEP', 62500, null, 'Teacher pay scale, step 1')
  ) v(person, cal, annual, hourly, basis) loop
    enterer := case when x.person = spec then dir else spec end;
    approver := case when x.person = dir or enterer = dir then chro else dir end;
    perform pg_temp.act(case when enterer = spec then 'hr_specialist' else 'hr_director' end);
    r := pg_temp.ok(enter_pay_rate(x.person, x.cal,
      greatest((select hire_date from hr_employees where person = x.person and org_id = current_org()), (select first_day from work_calendars where code = x.cal and school_year = sy_label and org_id = current_org())),
      x.basis, x.annual, x.hourly), 'pay rate ' || x.basis);
    if x.person <> (E || '12')::uuid then -- Hannah Lee's rate waits in the approval queue
      perform pg_temp.act(case when approver = chro then 'hr_chief' else 'hr_director' end);
      perform pg_temp.ok(approve_pay_rate((r ->> 'id')::uuid), 'approve pay rate ' || x.basis);
    end if;
  end loop;

  -- ---------- Credentials: the clerk enters, the specialist verifies (dates relative to today) ----------
  perform pg_temp.act('hr_clerk');
  for x in select * from (values
    (chro, 'HR-CERT', 700), (dir, 'HR-CERT', 64), (spec, 'COMPLIANCE', 210), (clerk, 'COMPLIANCE', 210),
    ((E || '01')::uuid, 'SBEC-PRIN', 1100), ((E || '01')::uuid, 'COMPLIANCE', 210), ((E || '01')::uuid, 'CPR', 300),
    ((E || '02')::uuid, 'SBEC-PRIN', 58), ((E || '02')::uuid, 'COMPLIANCE', 210),
    ((E || '03')::uuid, 'SBEC-PRIN', 1500), ((E || '03')::uuid, 'COMPLIANCE', -9),
    ((E || '04')::uuid, 'SBEC-CLASS', 980), ((E || '04')::uuid, 'COMPLIANCE', 210),
    ((E || '05')::uuid, 'SBEC-CLASS', 24), ((E || '05')::uuid, 'COMPLIANCE', 210),
    ((E || '06')::uuid, 'SBEC-CLASS', 1400), ((E || '06')::uuid, 'SBEC-SPED', 19), ((E || '06')::uuid, 'COMPLIANCE', 210),
    ((E || '07')::uuid, 'SBEC-CLASS', 77), ((E || '07')::uuid, 'COMPLIANCE', 210),
    ((E || '08')::uuid, 'SBEC-CLASS', 1650), ((E || '08')::uuid, 'COMPLIANCE', 210),
    ((E || '09')::uuid, 'SBEC-CLASS', -15), ((E || '09')::uuid, 'COMPLIANCE', 210),
    ((E || '10')::uuid, 'SBEC-CLASS', 600), ((E || '10')::uuid, 'CPR', 12), ((E || '10')::uuid, 'COMPLIANCE', 210),
    ((E || '11')::uuid, 'SBEC-CLASS', 1700),
    ((E || '12')::uuid, 'SBEC-CLASS', 1780), ((E || '12')::uuid, 'COMPLIANCE', 210),
    ((E || '13')::uuid, 'SBEC-CLASS', 330), ((E || '13')::uuid, 'COMPLIANCE', 210), ((E || '13')::uuid, 'CPR', -40),
    ((E || '14')::uuid, 'COMPLIANCE', 210),
    ((E || '15')::uuid, 'COMPLIANCE', 85), ((E || '15')::uuid, 'CPR', 400),
    (tch, 'COMPLIANCE', 210)
  ) v(person, ctype, left_days) loop
    perform pg_temp.ok(save_credential(x.person, x.ctype,
      case when x.ctype like 'SBEC%' then (2000000 + abs(hashtext(x.person::text || x.ctype)) % 999999)::text end,
      today + x.left_days - (select coalesce(renew_years, 1) * 365 from credential_types where id = x.ctype and org_id = current_org()),
      today + x.left_days), 'credential ' || x.ctype);
  end loop;
  perform pg_temp.act('hr_specialist');
  for x in select c.id from employee_credentials c where c.org_id = current_org() and c.person <> spec and c.verified_at is null
      and c.person <> (E || '11')::uuid order by c.entered_at loop
    perform pg_temp.ok(verify_credential(x.id), 'verify credential');
  end loop;

  -- ---------- Onboarding: HR's part done for the demo teacher; their own items wait for them ----------
  perform pg_temp.act('hr_clerk');
  for x in select id from onboarding_items where org_id = current_org() and person = tch and owner = 'hr' and done_at is null and item_key not in ('clearance', 'credential') and paper is null loop
    perform pg_temp.ok(complete_onboarding_item(x.id, 'Done (demo)'), 'onboarding item');
  end loop;
  for x in select id from onboarding_items where org_id = current_org() and person = (E || '11')::uuid and item_key = 'accounts' and done_at is null loop
    perform pg_temp.ok(complete_onboarding_item(x.id, 'Requested from Technology (demo)'), 'onboarding accounts');
  end loop;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);

  -- The hourly sweep raises the expiring and expired credentials and gives each person (and supervisor) a task
  perform hr_sweep();
end $$;
-- ===========================================================================
-- Part 5. Leave and absences (migration 0019): this year's leave grants, a transfer of state personal leave, and
-- absences that show each rule: sick days that fall back to state personal leave, days docked when every balance is
-- gone, FMLA with paid leave running alongside, jury duty, and requests waiting for a decision. Synthetic people only.
-- Dates come from the demo district's seed date. Runs once.
-- ===========================================================================
do $$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  dir constant uuid := 'd0000000-0000-0000-0000-00000000000f';
  tch constant uuid := 'd0000000-0000-0000-0000-000000000012';
  E constant text := 'd1000000-0000-0000-0000-0000000000';
  today date := least(current_date, coalesce((select seeded_at::date from organizations where id = current_org()), current_date));
  sy_label text; cal uuid; wd date[]; i int; r jsonb; x record;
begin
  if not exists (select 1 from pg_tables where tablename = 'leave_ledger') then
    raise notice 'Run migration 0019 first; skipping Part 5.';
    return;
  end if;
  if exists (select 1 from leave_ledger where org_id = current_org()) then -- this district only
    raise notice 'Leave demo already loaded; skipping Part 5.';
    return;
  end if;
  select id, school_year into cal, sy_label from work_calendars
  where org_id = current_org() and code = '187SEP' and today between first_day - 60 and last_day order by first_day desc limit 1;
  if cal is null then raise notice 'No teacher calendar; skipping Part 5.'; return; end if;
  -- The teacher calendar's workdays; i is the first workday on or after today (absences sit before it, requests after)
  wd := array(select day from calendar_workdays where org_id = current_org() and calendar = cal order by day);
  i := coalesce((select min(n) from generate_subscripts(wd, 1) n where wd[n] >= today), array_length(wd, 1));
  i := greatest(i, 25);   -- early in the year, the "past" absences fall in the first weeks instead

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'hr_specialist') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- The year's grants (the Specialist), and state personal leave transferred in from another district ----------
  perform pg_temp.ok(grant_annual_leave(sy_label), 'leave grants');
  perform pg_temp.ok(adjust_leave((E || '05')::uuid, 'STPB', 23.5, 'Transferred from a prior Texas district (TEC 22.003(a))', 'Carryover', sy_label), 'carryover Lena');
  perform pg_temp.ok(adjust_leave((E || '13')::uuid, 'STPB', 41, 'Balance carried from the prior system, June 30', 'Carryover', sy_label), 'carryover David');
  perform pg_temp.ok(adjust_leave((E || '13')::uuid, 'LSL', 6, 'Local sick leave carried from the prior system, June 30', 'Carryover', sy_label), 'carryover David LSL');

  -- ---------- Absences HR entered (the Clerk) and the Director approved ----------
  for x in select * from (values
    -- person, type, first workday (back from today), workdays, use order, note
    ((E || '04')::uuid, 'LSL', 18, 2, null::text[], 'Sick (demo)'),
    ((E || '05')::uuid, 'LSL', 12, 1, null, 'Doctor''s appointment (demo)'),
    ((E || '09')::uuid, 'LSL', 24, 12, null, 'Extended illness (demo): every balance runs out, so 2 days are docked'),
    ((E || '07')::uuid, 'FML', 20, 10, array['STPB', 'LSL'], 'FMLA (demo): state personal, then local sick, run alongside'),
    ((E || '10')::uuid, 'JURY', 6, 2, null, 'Jury summons (demo)'),
    ((E || '14')::uuid, 'LSL', 9, 6, null, 'Illness (demo): local sick leave, then a day of state personal')
  ) v(person, ltype, back, days, use_order, note) loop
    perform pg_temp.act('hr_clerk');
    r := pg_temp.ok(request_absence(x.person, x.ltype, wd[i - x.back], wd[i - x.back + x.days - 1], null, x.use_order, x.note), 'absence ' || x.note);
    perform pg_temp.act('hr_director');
    perform pg_temp.ok(approve_absence((r ->> 'id')::uuid, 'Approved (demo)'), 'approve ' || x.note);
  end loop;

  -- ---------- Waiting for a decision: two staff requests and the demo teacher's own ----------
  perform pg_temp.act('hr_clerk');
  perform pg_temp.ok(request_absence((E || '13')::uuid, 'STPB', wd[least(i + 4, array_length(wd, 1))], wd[least(i + 5, array_length(wd, 1))],
    null, null, 'Family event (demo)'), 'pending David');
  perform pg_temp.ok(request_absence((E || '06')::uuid, 'LSL', wd[least(i + 2, array_length(wd, 1))], null, 0.5, null, 'Half day, appointment (demo)'), 'pending Sam');
  perform pg_temp.act('hr_employee');
  perform pg_temp.ok(request_absence(tch, 'STPB', wd[least(i + 8, array_length(wd, 1))], null, null, null, 'Personal day (demo)'), 'pending teacher');

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $$;

-- ===========================================================================
-- Part 6. Timekeeping (migration 0020): two kiosks, hourly staff with PINs, three weeks of punches and this week so
-- far. Two weeks are approved and sent to payroll; last week waits for the supervisors (one aide has a missing
-- clock-out to fix, the custodians worked overtime). A demo login for an hourly aide. Synthetic people only.
-- Demo kiosk key: DEMO-KIOSK. Demo PINs: the aide 2580, Rosa Mendez 1357, Luis Romero 4826, the HR clerk 3690.
-- ===========================================================================
do $$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  aide constant uuid := 'd0000000-0000-0000-0000-000000000013';
  rosa constant uuid := 'd1000000-0000-0000-0000-000000000015';
  luis constant uuid := 'd1000000-0000-0000-0000-000000000017';
  clerk constant uuid := 'd0000000-0000-0000-0000-000000000011';
  today date := least(current_date, coalesce((select seeded_at::date from organizations where id = current_org()), current_date));
  tz text; wk date; this_week date; c_rbe uuid; c_lms uuid; x record; d date; r jsonb; hired date; t record;
begin
  if not exists (select 1 from pg_tables where tablename = 'time_punches') then
    raise notice 'Run migration 0020 first; skipping Part 6.';
    return;
  end if;
  -- The hourly aide's login comes back on every run (Part 1 resets the demo logins)
  insert into people (id, full_name, title, level, email, employee_id, demo) values
    (aide, 'Demo Instructional Aide', 'Instructional Aide', 1, 'aide@demo.k12stack.org', 'DEMO-0019', true)
  on conflict (id) do update set full_name = excluded.full_name, title = excluded.title, employee_id = excluded.employee_id, demo = true;
  insert into people (id, full_name, title, level, employee_id) values (luis, 'Luis Romero (synthetic)', 'Custodian, Lakeview Middle', 1, 'DEMO-1117')
  on conflict (id) do update set full_name = excluded.full_name, title = excluded.title;
  insert into demo_personas (key, stack, role_label, is_default, label, description, person, renter_org, sort) values
    ('hr_hourly', 'hr', 'Employee (hourly aide)', false, 'Human Resource Stack', 'An hourly employee''s view: clock in and out, this week''s hours, timesheets, leave', aide, null, 65)
  on conflict (key) do update set stack = excluded.stack, role_label = excluded.role_label, label = excluded.label,
    description = excluded.description, person = excluded.person, sort = excluded.sort;
  if exists (select 1 from time_punches where org_id = current_org()) then
    raise notice 'Timekeeping demo already loaded; skipping Part 6.';
    return;
  end if;
  if not exists (select 1 from positions where org_id = current_org() and code = 'P-RBE-001') then
    raise notice 'Load Part 4 first; skipping Part 6.';
    return;
  end if;
  tz := _hr_tz();
  this_week := _hr_week_start(today);


  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'hr_director') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- Two positions, filled before the system ----------
  perform pg_temp.ok(save_position('A-RBE-201', 'Instructional Aide', 'RBE', null, '187SEP', 1, 'SAL-AUX', null, 'Paraprofessional 2', null, 'P-RBE-001'), 'position aide');
  perform pg_temp.ok(save_position('X-LMS-001', 'Custodian, Lakeview', 'LMS', null, '260JUL', 1, 'SAL-AUX', null, 'Auxiliary 2', null, 'P-LMS-001'), 'position custodian');
  for x in select * from (values (aide, 'A-RBE-201', '187SEP', 16.50, 'Paraprofessional pay scale, step 3'), (luis, 'X-LMS-001', '260JUL', 17.25, 'Auxiliary pay scale, grade 2')) v(person, code, cal, rate, basis) loop
    select first_day into hired from work_calendars where org_id = current_org() and code = x.cal and today between first_day - 60 and last_day order by first_day desc limit 1;
    hired := coalesce(hired, today - 120) - 400;
    insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, created_by)
    values (x.person, hired, 'Full time', 'Hourly', 'Nonexempt', 'd0000000-0000-0000-0000-00000000000f') on conflict do nothing;
    insert into position_assignments (position, person, starts, created_by)
    select id, x.person, hired, 'd0000000-0000-0000-0000-00000000000f' from positions where code = x.code and org_id = current_org();
    update positions set status = 'Filled' where code = x.code and org_id = current_org();
    insert into background_checks (person, kind, checked_on, result, entered_by)
    values (x.person, 'Fingerprint (FAST)', hired - 14, 'Cleared', 'd0000000-0000-0000-0000-000000000010');
    insert into registry_checks (person, checked_on, result, entered_by)
    values (x.person, hired - 14, 'Not listed', 'd0000000-0000-0000-0000-000000000010');
    perform pg_temp.act('hr_specialist');
    r := pg_temp.ok(enter_pay_rate(x.person, x.cal, (select first_day from work_calendars where org_id = current_org() and code = x.cal
      and today between first_day - 60 and last_day order by first_day desc limit 1), x.basis, null, x.rate), 'pay rate ' || x.code);
    perform pg_temp.act('hr_director');
    perform pg_temp.ok(approve_pay_rate((r ->> 'id')::uuid), 'approve pay ' || x.code);
  end loop;

  -- ---------- Kiosks and PINs ----------
  c_rbe := (pg_temp.ok(register_time_clock('Riverbend front office (demo)', 'RBE'), 'clock RBE') ->> 'id')::uuid;
  c_lms := (pg_temp.ok(register_time_clock('Lakeview custodial office (demo)', 'LMS'), 'clock LMS') ->> 'id')::uuid;
  update time_clocks set key_hash = _hr_hash(key_salt, 'DEMO-KIOSK') where id in (c_rbe, c_lms);
  perform pg_temp.act('hr_specialist');
  perform pg_temp.ok(set_time_pin('2580', aide), 'pin aide');
  perform pg_temp.ok(set_time_pin('1357', rosa), 'pin rosa');
  perform pg_temp.ok(set_time_pin('4826', luis), 'pin luis');
  perform pg_temp.ok(set_time_pin('3690', clerk), 'pin clerk');

  -- ---------- Punches: three weeks back and this week through yesterday, on each person's workdays ----------
  -- person, clock, shift pieces (start, end) as hh:mi, Saturday overtime in the last week
  for x in select * from (values
    (aide, c_rbe, '187SEP', array['07:30', '15:30'], false),
    (rosa, c_rbe, '260JUL', array['06:00', '11:30', '12:00', '15:00'], true),
    (luis, c_lms, '260JUL', array['14:00', '22:30'], false),
    (clerk, null::uuid, '260JUL', array['07:45', '12:00', '12:30', '16:45'], false)
  ) v(person, clock, cal, pieces, saturday) loop
    for d in select w.day from calendar_workdays w join work_calendars c on c.id = w.calendar
        where c.org_id = current_org() and c.code = x.cal and w.day >= this_week - 21 and w.day < today order by w.day loop
      for i in 1 .. array_length(x.pieces, 1) by 2 loop
        -- the aide forgot to clock out last Thursday
        insert into time_punches (person, punched_at, kind, source, clock, entered_by)
        values (x.person, (d + (x.pieces[i])::time + make_interval(mins => (abs(hashtext(x.person::text || d::text || i)) % 7) - 3)) at time zone tz,
          'In', case when x.clock is null then 'Web' else 'Kiosk' end, x.clock, x.person);
        continue when x.person = aide and d = this_week - 7 + 4;
        insert into time_punches (person, punched_at, kind, source, clock, entered_by)
        values (x.person, (d + (x.pieces[i + 1])::time + make_interval(mins => (abs(hashtext(x.person::text || d::text || i || 'o')) % 9) - 2)) at time zone tz,
          'Out', case when x.clock is null then 'Web' else 'Kiosk' end, x.clock, x.person);
      end loop;
    end loop;
    if x.saturday then
      insert into time_punches (person, punched_at, kind, source, clock, entered_by) values
        (x.person, ((this_week - 1) + time '07:00') at time zone tz, 'In', 'Kiosk', x.clock, x.person),
        (x.person, ((this_week - 1) + time '11:00') at time zone tz, 'Out', 'Kiosk', x.clock, x.person);
    end if;
  end loop;
  -- Luis stayed late for a Friday-night event last week
  update time_punches set punched_at = punched_at + interval '3 hours'
  where person = luis and kind = 'Out' and (punched_at at time zone tz)::date = this_week - 7 + 5 and org_id = current_org();

  -- ---------- Timesheets: the two earlier weeks approved and sent to payroll; last week waits ----------
  for t in select distinct person, _hr_week_start((punched_at at time zone tz)::date) as wk from time_punches where org_id = current_org() loop
    perform _hr_timesheet_sync(t.person, t.wk);
  end loop;
  perform pg_temp.act('hr_director');
  for t in select id from timesheets where org_id = current_org() and week_start < this_week - 7 and status <> 'Approved' and jsonb_array_length(exceptions) = 0 loop
    perform pg_temp.ok(approve_timesheet(t.id, 'Approved (demo)'), 'approve timesheet');
  end loop;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);

  -- The sweep reminds each supervisor about last week
  perform hr_time_sweep();
end $$;

-- ===========================================================================
-- Part 7. Employee relations (migration 0022): progressive discipline at several steps (one waiting for the hourly
-- aide to acknowledge), two investigations (one assigned to the HR Specialist), grievances at Level One, and
-- accommodation requests with no medical details. Synthetic people only. Runs once.
-- ===========================================================================
do $$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  aide constant uuid := 'd0000000-0000-0000-0000-000000000013';
  spec constant uuid := 'd0000000-0000-0000-0000-000000000010';
  E constant text := 'd1000000-0000-0000-0000-0000000000';
  luis constant uuid := 'd1000000-0000-0000-0000-000000000017';
  today date := current_date;
  r jsonb; c uuid;
begin
  if not exists (select 1 from pg_tables where tablename = 'er_cases') then
    raise notice 'Run migration 0022 first; skipping Part 7.';
    return;
  end if;
  if exists (select 1 from er_cases where org_id = current_org()) then
    raise notice 'Employee relations demo already loaded; skipping Part 7.';
    return;
  end if;
  if not exists (select 1 from hr_employees where org_id = current_org() and person = aide) then
    raise notice 'Load Parts 4 and 6 first; skipping Part 7.';
    return;
  end if;

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'hr_director') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- Progressive discipline ----------
  perform pg_temp.ok(issue_discipline(luis, 'Attendance', 1, 'Late to the evening shift', 'Arrived after 2:15 PM on three days in two weeks.',
    'Arrive by 2:00 PM, or call the head custodian before the shift.'), 'discipline luis 1');
  r := pg_temp.ok(issue_discipline(luis, 'Attendance', 2, 'Late again after a verbal warning', 'Arrived at 2:40 PM after the documented warning.',
    'Arrive by 2:00 PM. A further late arrival leads to a final written warning.'), 'discipline luis 2');
  perform pg_temp.ok(issue_discipline((E || '10')::uuid, 'Conduct', 2, 'Unprofessional language at practice', 'Used profanity toward a game official on the field.',
    'Model the conduct expected of students (Educators'' Code of Ethics, 19 TAC 247.2).', null, 'In front of students and families'), 'discipline tyrell');
  perform pg_temp.ok(issue_discipline(aide, 'Attendance', 1, 'Two absences without calling in', 'Absent without notice on two Mondays this month.',
    'Call the front office before 7:00 AM on any day you will be absent.'), 'discipline aide');
  -- Luis signs for the first notice and answers it
  update er_cases set acknowledged_at = now() - interval '9 days', status = 'Acknowledged', employee_response = 'My bus route changed; I have a new route now.'
  where org_id = current_org() and person = luis and step = 1;
  update er_cases set opened_on = today - 12 where org_id = current_org() and person = luis and step = 1;

  -- ---------- Investigations ----------
  r := pg_temp.ok(open_investigation((E || '08')::uuid, 'Workplace misconduct', 'Lab safety concerns',
    'A colleague reports chemicals left unsecured in the science prep room and students sent in alone.', (E || '07')::uuid, true), 'investigation 1');
  c := (r ->> 'id')::uuid;
  perform pg_temp.ok(assign_investigation(c, spec, today + 14), 'assign investigation 1');
  perform pg_temp.act('hr_specialist');
  perform pg_temp.ok(add_case_note(c, 'Interview', 'Interviewed the complaining teacher; photographs of the prep room received.'), 'interview 1');
  perform pg_temp.ok(add_case_note(c, 'Evidence', 'Checked the chemical inventory log: two entries missing for last week.'), 'evidence 1');
  perform pg_temp.act('hr_director');
  perform pg_temp.ok(open_investigation((E || '13')::uuid, 'Harassment or discrimination', 'Comments in the workroom',
    'An anonymous report of repeated comments about a colleague''s accent.', null, false), 'investigation 2');

  -- A report of harm to a student: the 48-hour report to SBEC starts when the district learns of it (TEC 22A.051)
  perform pg_temp.ok(open_investigation((E || '09')::uuid, 'Educator misconduct', 'Messages to a student',
    'A parent reports late-night messages to a student on a personal phone.', null, true, true, now() - interval '20 hours'), 'investigation 3');

  -- ---------- Grievances ----------
  perform pg_temp.act('hr_specialist');
  r := pg_temp.ok(file_grievance(today - 4, 'Overtime assignments', 'Weekend event overtime went to the same two people all fall.',
    'Rotate event overtime by seniority.', (E || '15')::uuid), 'grievance rosa');
  perform pg_temp.act('hr_director');
  perform pg_temp.ok(decide_grievance((r ->> 'id')::uuid, 'Partly granted', 'Overtime will rotate from a posted list starting in January; past assignments stand.'), 'decide rosa');
  perform pg_temp.act('hr_hourly');
  perform pg_temp.ok(file_grievance(today - 2, 'Duty schedule', 'I was given bus duty every afternoon this month without notice.',
    'Share afternoon bus duty on a posted rotation.'), 'grievance aide');

  -- ---------- Accommodations (no medical details) ----------
  perform pg_temp.act('hr_specialist');
  r := pg_temp.ok(request_accommodation('Pregnancy (PWFA)', 'More frequent short breaks and a stool during hall duty.', (E || '05')::uuid), 'accommodation lena');
  perform pg_temp.act('hr_director');
  perform pg_temp.ok(decide_accommodation((r ->> 'id')::uuid, 'Approved', 'A stool at the hall duty post; a 5-minute break each hour, covered by the team.',
    'Reasonable and effective; no undue hardship.', today + 120, false), 'decide lena');
  perform pg_temp.act('hr_specialist');
  perform pg_temp.ok(request_accommodation('Disability (ADA)', 'An anti-fatigue mat and a cart for the evening route.', (E || '15')::uuid), 'accommodation rosa');

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $$;

-- Bank accounts (BF-05). Last: the fund cash accounts they hold are opened by BF-02 as the demo's invoices and
-- payment runs post, so the link has to be made after that has happened. Synthetic, and the last four digits are
-- the only part of an account number this system stores anywhere.
-- The depository fields record what a district would have done: a two-year term coinciding with the fiscal year
-- (Tex. Educ. Code 45.205), selected on the uniform form (45.206; 19 TAC 109.51), with a board date.
-- created_by is the finance chief, as it would be: 0095 routes save_bank_account through core's save_record, so a
-- bank account now carries its creator and the rule that whoever creates a record cannot pay it has something to read.
insert into records (kind, key, name, data, owner_stack, created_by) values
  ('bank_account', 'OPER', 'Operating account at Gulf Coast State Bank (demo)',
   '{"bank":"Gulf Coast State Bank","purpose":"Operating","last4":"4417","selected_by":"Request for proposals","depository_term_start":"2025-07-01","depository_term_end":"2027-06-30","board_action":"2025-05-19","collateral_method":"Pledged securities held by a third-party custodian","surety_bond":false}',
   'finance', 'd0000000-0000-0000-0000-000000000002'),
  ('bank_account', 'BOND2023', '2023 bond construction account at Gulf Coast State Bank (demo)',
   '{"bank":"Gulf Coast State Bank","purpose":"Bond and construction","last4":"8820","selected_by":"Request for proposals","depository_term_start":"2025-07-01","depository_term_end":"2027-06-30","board_action":"2025-05-19","collateral_method":"Pledged securities held by a third-party custodian","surety_bond":false}',
   'finance', 'd0000000-0000-0000-0000-000000000002')
on conflict (org_id, kind, key) do nothing;

-- Pooled cash: the operating account holds the general fund; the bond account holds the capital projects funds.
insert into bank_cash_accounts (bank_account, account)
select b.id, c.id from records b, records c
 where b.kind = 'bank_account' and c.kind = 'account_code'
   and b.org_id = current_org() and c.org_id = current_org()   -- this district's accounts only: sandboxes share the table (0184)
   and c.data -> 'fasrg' ->> 'object' = '1110'
   and ((b.key = 'OPER' and c.data -> 'fasrg' ->> 'fund' = '199')
     or (b.key = 'BOND2023' and c.data -> 'fasrg' ->> 'fund' in ('616', '617')))
on conflict do nothing;

-- The runs above were released before the bank accounts existed, so their payments were numbered from no bank
-- account. Now that the cash is in bank accounts, give each payment its account and number it the way a district's
-- check stock would be: the operating account's checks from 10418, the bond account's from 2201 (BF-09).
do $$ declare b record; begin
  if to_regclass('public.payments') is null then return; end if;
  update payments p set bank_account = m.bank_account
    from journal_lines l join bank_cash_accounts m on m.account = l.account and m.org_id = l.org_id
   where p.org_id = current_org() and p.bank_account is null and l.entry = p.entry and l.org_id = p.org_id and l.credit > 0;
  for b in select r.id, x.base from records r join (values ('OPER', 10418), ('BOND2023', 2201)) x(k, base) on r.key = x.k
            where r.kind = 'bank_account' and r.org_id = current_org() loop
    continue when not exists (select 1 from payments where org_id = current_org() and bank_account = b.id and number < b.base);
    update payments p set number = b.base + x.n - 1
      from (select id, row_number() over (order by paid_on, created_at, length(id), id) n from payments
             where org_id = current_org() and bank_account = b.id) x
     where p.id = x.id and p.org_id = current_org();
    insert into payment_numbers (bank_account, next_number)
      values (b.id::text, (select max(number) + 1 from payments where org_id = current_org() and bank_account = b.id))
    on conflict (org_id, bank_account) do update set next_number = excluded.next_number;
  end loop;
  delete from payment_numbers where org_id = current_org() and bank_account = 'none'
     and not exists (select 1 from payments where org_id = current_org() and bank_account is null);
end $$;

-- Money coming in (BF-21). Three receipts the office has written and not banked yet -- which is what the
-- Receipts screen exists to show, because cash in a drawer is the risk -- and two that went to the bank as one
-- deposit, posted as one entry. One of the undeposited receipts is older than the district's own three-day rule,
-- so the screen has something to flag.
--
-- Run through the real functions as the demo staff, like Part 2: the clerk writes the receipts and the finance
-- chief banks them, so the authority split and the posting rules are what produced these numbers. That split is
-- also the control 0104 added -- whoever banked the money cannot sign the reconciliation that covers it. The chief
-- already released the payment runs, so the chief is the one person who cannot sign; the accounts payable manager
-- did neither, and is who a visitor signs the reconciliations as.
--
-- All of it is in the general fund, because that is the only fund whose cash account the demo operating account
-- holds. A deposit carrying two funds is the more interesting case and is covered by the test
-- (stacks/finance/tests/receipts-deposits.test.sql) rather than here, where the demo would refuse it as
-- unreconcilable -- which is the guard working, not a bug.
do $$
declare uid constant uuid := 'd0000000-0000-0000-0000-0000000000ff';
  acct uuid; dep text; r jsonb; x record; first_load boolean; grant_load boolean; bond_load boolean;
begin
  select id into acct from records where kind = 'bank_account' and key = 'OPER' and org_id = current_org();
  if acct is null then return; end if;
  -- A district loaded before 2026-12-01 coded rent to 5744, which the state uses for foundations and gifts.
  update records set name = '199-00-5743.00-999 Facility rental revenue (demo)', data = jsonb_set(data, '{fasrg,object}', '"5743"')
   where kind = 'account_code' and key = 'RENT' and org_id = current_org() and data -> 'fasrg' ->> 'object' = '5744';

  first_load := not exists (select 1 from receipts where org_id = current_org());   -- this district only (sandboxes have their own copies)
  grant_load := not exists (select 1 from receipts where org_id = current_org() and payer = 'Riverbend Education Foundation');
  bond_load := not exists (select 1 from receipts where org_id = current_org() and payer = 'Series 2023 bond sale (demo)');
  if not first_load and not grant_load and not bond_load then
    raise notice 'BF-21 demo receipts already loaded; skipping.';
    return;
  end if;

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'bo_ap_clerk')
    on conflict (auth_user_id) do update set persona = 'bo_ap_clerk';

  if first_load then
  -- The clerk writes five receipts. Nothing reaches the ledger: a receipt is not a deposit.
  update demo_sessions set persona = 'bo_ap_clerk' where auth_user_id = uid;
  for x in select * from (values
      (5, 'Riverbend Booster Club',  'Check', '1043',  1250.00, 'LOCAL', 'Gate receipts, Riverbend game'),
      (1, 'Walk-in payment',         'Cash',  null,      45.00, 'LOCAL', 'Replacement for a lost library book'),
      (0, 'Lakeview PTO',            'Check', '2287',   310.00, 'LOCAL', 'PTO donation toward playground shade'),
      (3, 'Gulf Coast Youth Soccer', 'Check', '7781',   600.00, 'RENT',  'Saturday gym rental, three dates'),
      (3, 'Coastal Hardware',        'Check', '88431',  120.00, 'HVACP', 'Refund of an overcharge on PO-2300')
    ) v(ago, payer, method, ref, amount, code, what) loop
    r := save_receipt(current_date - x.ago, x.payer, x.method, x.amount,
           (select key from records where kind = 'account_code' and key = x.code and org_id = current_org()),
           x.what, x.ref);
    if coalesce(r ->> 'allowed', 'false') <> 'true' then
      raise notice 'BF-21 demo: receipt for % refused: %', x.payer, r ->> 'reason';
    end if;
  end loop;

  -- The hall rental and the vendor refund go to the bank together. The refund is coded back to the expenditure
  -- account it was paid from, so it reduces the spending rather than being called revenue -- and 0105 makes that
  -- mean something: the 120.00 goes back on the budget for HVAC repair parts, where the campus can spend it again.
  r := open_deposit('OPER', current_date - 2, 'SLIP-40118');
  dep := r ->> 'id';
  if dep is null then
    raise notice 'BF-21 demo: the deposit could not be opened: %', r ->> 'reason';
  else
    for x in select id from receipts where payer in ('Gulf Coast Youth Soccer', 'Coastal Hardware') and org_id = current_org() loop
      perform add_to_deposit(x.id, dep);
    end loop;
    update demo_sessions set persona = 'bo_finance_chief' where auth_user_id = uid;
    r := record_deposit(dep);
    if coalesce(r ->> 'allowed', 'false') <> 'true' then
      raise notice 'BF-21 demo: the deposit was not recorded (%), so it stays a draft on the Receipts screen', r ->> 'reason';
    end if;
  end if;
  end if;

  -- A larger receipt, banked on its own four days ago, so the general fund's cash reads like money a district
  -- has rather than a number below zero (work order 2026-12-01, Task 0.3). It is coded to an account this seed
  -- already has: no state object code is added here. The capital projects fund is left as it is: its cash only
  -- turns positive when bond proceeds are recorded, and that needs an object code read from the state's guide.
  -- Both wires are dated no later than the last day of last month, whatever day the demo is loaded: the demo's story
  -- is that last month can't close until both bank accounts are reconciled, and that needs cash in each that month.
  if grant_load then
    update demo_sessions set persona = 'bo_ap_clerk' where auth_user_id = uid;
    r := save_receipt(least(current_date - 4, (date_trunc('month', current_date) - interval '1 day')::date), 'Riverbend Education Foundation', 'Wire', 28500.00,
           (select key from records where kind = 'account_code' and key = 'GIFTS' and org_id = current_org()),
           'Annual grant for campus libraries', 'REF-2026-11');
    if coalesce(r ->> 'allowed', 'false') <> 'true' then
      raise notice 'Demo: the foundation receipt was refused: %', r ->> 'reason';
    else
      r := open_deposit('OPER', least(current_date - 4, (date_trunc('month', current_date) - interval '1 day')::date), 'WIRE-REF-2026-11');
      dep := r ->> 'id';
      if dep is null then
        raise notice 'Demo: the foundation deposit could not be opened: %', r ->> 'reason';
      else
        perform add_to_deposit(rc.id, dep) from receipts rc where rc.payer = 'Riverbend Education Foundation' and rc.org_id = current_org();
        update demo_sessions set persona = 'bo_finance_chief' where auth_user_id = uid;
        r := record_deposit(dep);
        if coalesce(r ->> 'allowed', 'false') <> 'true' then
          raise notice 'Demo: the foundation deposit was not recorded (%)', r ->> 'reason';
        end if;
      end if;
    end if;
  end if;

  -- The bond sale that pays for the construction. Without it the capital projects fund shows the builders paid
  -- from money the district never received. Object 7911, Issuance of Bonds, is the state's code for the face
  -- amount of bonds issued (FASRG Version 20, Module 1 FAR Appendices, A.4.7; read 2026-12-01).
  if bond_load then
    update demo_sessions set persona = 'bo_ap_clerk' where auth_user_id = uid;
    r := save_receipt(least(current_date - 20, (date_trunc('month', current_date) - interval '1 day')::date), 'Series 2023 bond sale (demo)', 'Wire', 12000000.00,
           (select key from records where kind = 'account_code' and key = 'BONDP' and org_id = current_org()),
           'Face amount of the Series 2023 bonds, received from the paying agent', 'BOND-2023-CLOSE');
    if coalesce(r ->> 'allowed', 'false') <> 'true' then
      raise notice 'Demo: the bond proceeds receipt was refused: %', r ->> 'reason';
    else
      r := open_deposit('BOND2023', least(current_date - 20, (date_trunc('month', current_date) - interval '1 day')::date), 'WIRE-BOND-2023');
      dep := r ->> 'id';
      if dep is null then
        raise notice 'Demo: the bond proceeds deposit could not be opened: %', r ->> 'reason';
      else
        perform add_to_deposit(rc.id, dep) from receipts rc where rc.payer = 'Series 2023 bond sale (demo)' and rc.org_id = current_org();
        update demo_sessions set persona = 'bo_finance_chief' where auth_user_id = uid;
        r := record_deposit(dep);
        if coalesce(r ->> 'allowed', 'false') <> 'true' then
          raise notice 'Demo: the bond proceeds deposit was not recorded (%)', r ->> 'reason';
        end if;
      end if;
    end if;
  end if;

  -- Leave nothing behind: every other block in Part 2 ends this way, and core/tests/demo.test.sql checks it.
  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $$;

-- The setup checklist's last three steps (UX-09), so the demo opens as a district that has finished setting up:
--   1. the board threshold carries the board action that adopted it
--   2. the district's investment policy is uploaded and attested by the chief over finance
--   3. the general fund's opening balance is brought over: the AP Manager loads it, the Finance Chief posts it
-- All synthetic. The policy document is a stand-in with no real text behind it; its allowed types are the demo
-- district's own words, not a statement of what state law allows.
do $$
declare uid uuid := 'd0000000-0000-0000-0000-0000000000f8'; doc uuid; r jsonb;
begin
  if not exists (select 1 from records where kind = 'bank_account' and key = 'OPER' and org_id = current_org()) then return; end if;

  update settings set board_action = 'Board action 2026-08-17, item 9: CH(LOCAL) adopted (demo)',
         set_by = 'd0000000-0000-0000-0000-000000000002', set_at = now()
   where key = 'board_threshold' and org_id = current_org() and set_by is null;

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'bo_finance_chief')
    on conflict (auth_user_id) do update set persona = 'bo_finance_chief';

  if not exists (select 1 from investment_policies where org_id = current_org()) then
    insert into documents (title, kind, sha256, created_by)
      values ('Investment policy CDA(LOCAL), adopted 2026-08-17 (demo, synthetic)', 'policy',
              encode(sha256('Demo ISD investment policy CDA(LOCAL) (synthetic stand-in)'::bytea), 'hex'), 'd0000000-0000-0000-0000-000000000002')
      returning id into doc;
    r := attest_investment_policy('CDA(LOCAL) 2026 (demo)', date '2026-08-17', 'Board action 2026-08-17, item 10 (demo)', doc,
                                  (current_date + interval '9 months')::date,
                                  array['Certificates of deposit', 'Local government investment pool', 'U.S. Treasury obligations'], 365);
    if not (r ->> 'allowed')::boolean then raise exception 'Demo investment policy: %', r ->> 'reason'; end if;
  end if;

  if not exists (select 1 from opening_balances where org_id = current_org()) then
    insert into records (kind, key, name, data, owner_stack, created_by)
      values ('account_code', '199-3600', '199-00-3600.00-999 Unassigned fund balance (demo)',
              '{"fasrg":{"fund":"199","function":"00","object":"3600","sub":"00","org":"999","pic":"99"}}', 'finance', 'd0000000-0000-0000-0000-000000000004')
      on conflict do nothing;
    update demo_sessions set persona = 'bo_ap_manager' where auth_user_id = uid;
    r := add_opening_balance_line(date '2026-09-01', '199-1110', 250000, null, 'Cash brought over from the old system (demo)');
    if not (r ->> 'allowed')::boolean then raise exception 'Demo opening balance: %', r ->> 'reason'; end if;
    r := add_opening_balance_line(date '2026-09-01', '199-3600', null, 250000, 'Unassigned fund balance at the start of the year (demo)');
    if not (r ->> 'allowed')::boolean then raise exception 'Demo opening balance: %', r ->> 'reason'; end if;
    update demo_sessions set persona = 'bo_finance_chief' where auth_user_id = uid;
    r := post_opening_balance('199');
    if not (r ->> 'allowed')::boolean then raise exception 'Demo opening balance: %', r ->> 'reason'; end if;
  end if;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $$;

-- A bank statement to reconcile (BF-06). Three things on it need a person, and nothing else does:
--   1. a service charge the ledger has never heard of                       -> an unmatched line
--   2. the bank has taken one vendor payment twice                          -> an unmatched line beside its twin
--   3. one payment the district released has not reached the bank yet       -> an outstanding check, worked out
--                                                                              from the ledger, not typed in
-- Every other line matches itself. The difference between the bank and the books is exactly the two unmatched
-- lines, which is what a reconciliation is for. The demo stops short of signing: there is work left to do on
-- it, and that is the point of the screen.
-- Unsigned demo statements from an earlier load are rebuilt, so a district loaded before the receipts existed
-- gets the same statements as a fresh one. Once anything is signed or matched by hand they are left alone.
do $$
declare acct uuid; st text; book numeric; opened numeric; held text; twice text; b record;
begin
  if not exists (select 1 from records where kind = 'bank_account' and key = 'OPER' and org_id = current_org()) then return; end if;
  if exists (select 1 from reconciliations where org_id = current_org())
     or exists (select 1 from bank_statements where org_id = current_org() and filename not in ('gulf-coast-november.csv', 'gulf-coast-bond-november.csv'))
     or exists (select 1 from bank_lines where org_id = current_org() and match_kind = 'By hand') then
    raise notice 'Bank statement demo already loaded and in use; skipping.';
    return;
  end if;
  delete from bank_statements where org_id = current_org() and filename in ('gulf-coast-november.csv', 'gulf-coast-bond-november.csv');

  -- The operating account carries the three things to settle. The bond account's statement agrees with the books
  -- line for line and is ready to sign, so a visitor can reconcile both accounts and then close the month
  -- (0111 stops a month closing while cash that moved has not been reconciled).
  for b in select * from (values ('OPER', 'gulf-coast-november.csv', true), ('BOND2023', 'gulf-coast-bond-november.csv', false)) v(key, filename, messy) loop
    select id into acct from records where kind = 'bank_account' and key = b.key and org_id = current_org();
    continue when acct is null;

    -- What the ledger says moved through this account. Read from the tables with this district named on every
    -- join, not from the bank_cash_movements view: the seed runs as the database owner, who sees every sandbox,
    -- and a sandbox keeps the demo's entry and invoice numbers.
    drop table if exists _moved;
    create temp table _moved as
    select e.id as entry, e.entry_date, e.source, sum(l.debit) - sum(l.credit) as amount,
           (select r.name from invoices i join records r on r.id = i.vendor and r.org_id = i.org_id
             where i.id = e.source and i.org_id = current_org()) as vendor
      from journal_lines l
      join journal_entries e on e.id = l.entry and e.org_id = l.org_id
      join bank_cash_accounts m on m.account = l.account and m.org_id = l.org_id
     where l.org_id = current_org() and journal_in_books(e.status) and m.bank_account = acct
       and e.source is distinct from 'opening_balance'     -- brought over, not a movement: it is the statement's opening balance
     group by e.id, e.entry_date, e.source;
    continue when not exists (select 1 from _moved);

    -- On the operating account: the payment still on its way to the bank, and the one the bank took twice.
    held := null; twice := null;
    if b.messy then select max(source), min(source) into held, twice from _moved where amount < 0; end if;
    select coalesce(sum(amount), 0) into book from _moved;
    select coalesce(sum(l.debit) - sum(l.credit), 0) into opened
      from journal_lines l join journal_entries e on e.id = l.entry and e.org_id = l.org_id
      join bank_cash_accounts m on m.account = l.account and m.org_id = l.org_id
     where l.org_id = current_org() and journal_in_books(e.status) and m.bank_account = acct and e.source = 'opening_balance';

    insert into bank_statements (bank_account, statement_date, opening_balance, closing_balance, filename)
      values (acct, current_date, opened,
              opened + book - case when b.messy then 35 else 0 end
                - coalesce((select amount from _moved where source = held), 0)
                + coalesce((select amount from _moved where source = twice and held <> twice), 0),
              b.filename)
      returning id into st;

    insert into bank_lines (statement, bank_account, posted_date, description, reference, amount)
    select st, acct, c.entry_date,
           case when c.amount > 0 then 'DEPOSIT ' || c.source else 'ACH DEBIT ' || upper(coalesce(c.vendor, 'VENDOR')) end,
           c.source, c.amount
      from _moved c where c.source is distinct from held;

    if b.messy then
      insert into bank_lines (statement, bank_account, posted_date, description, reference, amount)
        values (st, acct, current_date, 'ACCOUNT ANALYSIS SERVICE CHARGE', null, -35);
    end if;

    perform match_bank_lines(st);

    -- The second debit goes in after matching, so the first one is settled and this one is left for a person.
    if b.messy and held <> twice then
      insert into bank_lines (statement, bank_account, posted_date, description, reference, amount, note)
      select st, acct, current_date, 'ACH DEBIT ' || upper(coalesce(c.vendor, 'VENDOR')), c.source, c.amount,
             'the same payment, ' || c.source || ', is already on this statement and matched. The bank appears to have taken it twice.'
        from _moved c where c.source = twice;
    end if;
  end loop;
  drop table if exists _moved;
end $$;

-- Coding rules (UX-01): what requesters choose, and the account each goes to, with the reason. Library books have no
-- rule yet, so Riverbend's request for them waits for Accounts Payable to code it.
do $$ declare who uuid; begin
  if to_regclass('public.coding_rules') is null or exists (select 1 from coding_rules where org_id = current_org()) then return; end if;
  insert into coding_rules (category, organization, funding, account, note, created_by)
  select x.c, null, null, r.id, x.n, 'd0000000-0000-0000-0000-000000000005'
    from (values ('Maintenance supplies', 'SUP', 'Parts and supplies the maintenance shops use.'),
                 ('HVAC parts', 'HVACP', 'Repair parts for heating and cooling equipment have their own line, so HVAC spending can be watched.'),
                 ('Custodial supplies', 'CUST', 'Cleaning chemicals, paper and custodial equipment.'),
                 ('Contracted repairs', 'CONTR', 'Work a contractor does, parts and labor together (object 6249).'),
                 ('Classroom supplies', 'INSTR', 'Instructional supplies for any campus.')) x(c, k, n)
    join records r on r.kind = 'account_code' and r.key = x.k and r.org_id = current_org();
  select requested_by into who from requisitions where org_id = current_org() and title like 'Classroom supplies%' limit 1;
  insert into requisitions (title, department, account, vendor, amount, status, note, requested_by, buy_category, buy_organization, buy_funding)
  select 'Library books, Riverbend (demo)', 'maintenance', null, v.id, 1840, 'Needs coding',
         'There is no coding rule yet for Library books for RBE. Accounts Payable codes it, and can make that the rule for next time.', who,
         'Library books', 'RBE', 'Local'
    from records v where v.kind = 'vendor' and v.key = 'V-LONESTAR' and v.org_id = current_org() and who is not null;
end $$;

-- Next year's budget (BF-16): the organization codes, and a working version built from this year's adopted budget, with
-- one request from maintenance and its reason.
do $$ declare v text; begin
  if to_regclass('public.budget_versions') is null or exists (select 1 from budget_versions where org_id = current_org()) then return; end if;
  insert into budget_organizations (code, name, location, department) values
    ('999', 'District-wide (demo)', null, 'maintenance'),
    ('101', 'Riverbend Elementary (demo)', (select id from records where kind = 'location' and key = 'RBE' and org_id = current_org()), null),
    ('041', 'Lakeview Middle (demo)', (select id from records where kind = 'location' and key = 'LMS' and org_id = current_org()), null);
  insert into budget_versions (fiscal_year, kind, built_from, note, created_by)
    values (fiscal_year() + 1, 'Working', 'adopted', format('Starts from the budget adopted for %s.', fiscal_year()), 'd0000000-0000-0000-0000-000000000004')
    returning id into v;
  insert into budget_version_lines (version, account, organization, amount)
  select v, b.account, r.data -> 'fasrg' ->> 'org', b.amount from budget_lines b join records r on r.id = b.account
   where b.fiscal_year = fiscal_year() and b.org_id = current_org();
  update budget_version_lines l set amount = round(l.amount * 1.12, 2),
         justification = 'Two rooftop units at Lakeview reach the end of their life next year; parts prices rose about 12% this year.',
         requested_by = 'd0000000-0000-0000-0000-000000000006', requested_at = now() - interval '2 days'
    from records r where r.id = l.account and r.key = 'HVACP' and l.version = v;
  -- Since 0840 the ask sits beside the figure until someone decides: one line waits, one is decided
  if to_regclass('public.budget_position_runs') is null then return; end if;
  update budget_version_lines l set starting = b.amount, asked = case when l.requested_by is not null then l.amount end, amount = b.amount from budget_lines b where b.org_id = current_org() and b.account = l.account and b.fiscal_year = fiscal_year() and l.version = v;
  update budget_version_lines l set recommended = round(l.starting * 1.08, 2), recommended_by = 'd0000000-0000-0000-0000-000000000004', recommended_at = now() - interval '1 day', recommend_note = 'One unit next year and the other the year after.'
    from records r where r.id = l.account and r.key = 'HVACP' and l.version = v;
  update budget_version_lines l set asked = round(l.starting * 1.10, 2), justification = 'More classrooms are in use next year.', requested_by = 'd0000000-0000-0000-0000-000000000006', requested_at = now() - interval '6 days',
         recommended = round(l.starting * 1.05, 2), recommended_by = 'd0000000-0000-0000-0000-000000000004', recommended_at = now() - interval '4 days', decided = round(l.starting * 1.05, 2), amount = round(l.starting * 1.05, 2), decided_by = 'd0000000-0000-0000-0000-000000000002', decided_at = now() - interval '3 days', decide_note = 'As recommended.'
    from records r where r.id = l.account and r.key = 'CUST' and l.version = v;
  -- The benefit account beside each pay account, a made-up retirement percent, and one position finance proposed
  insert into records (kind, key, name, data) select 'account_code', x.k, x.n, jsonb_build_object('fasrg', jsonb_build_object('fund', '199', 'function', x.f, 'object', '6149', 'sub', '00', 'org', '999', 'pic', '99'))
    from (values ('BEN-TCH', '199-11-6149.00-999 Teacher benefits (demo)', '11'), ('BEN-ADM', '199-23-6149.00-999 Campus administration benefits (demo)', '23'), ('BEN-CO', '199-41-6149.00-999 Central office benefits (demo)', '41'), ('BEN-AUX', '199-51-6149.00-999 Custodial benefits (demo)', '51')) x(k, n, f)
   where not exists (select 1 from records r where r.org_id = current_org() and r.kind = 'account_code' and r.key = x.k);
  update settings set value = '8'::jsonb, basis = 'A made-up percent for the demo.' where org_id = current_org() and key = 'position_retirement_rate' and value = 'null'::jsonb;
  insert into position_budget (position, title, fte, account, status, annual_rate, rate_source, justification, updated_by)
    values ('PROP-' || nextval('position_proposal_seq'), 'Reading interventionist (demo)', 1, (select id from records where org_id = current_org() and kind = 'account_code' and key = 'SAL-TCH'), 'Proposed', 61000, 'finance estimate', 'Third grade reading at Riverbend needs one more small group.', 'd0000000-0000-0000-0000-000000000004');
end $$;

commit;
select set_config('k12.org', '', false);
