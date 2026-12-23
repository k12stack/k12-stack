select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- Synthetic test org. No real people.
-- ids: 0..01 architect, 02 superintendent, 03 CFO, 04 COO, 05 maintenance director,
--      06 maintenance manager, 07 maintenance clerk, 08 maintenance specialist, 09 trustee,
--      10 purchasing manager, 11 technician (reports to the manager), 12 AP clerk, 13 AP manager,
--      14 AP specialist, 15 purchasing specialist, 16 rentals specialist, 17 rentals director,
--      18 capital project manager, 19 director of construction
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid from generate_series(1, 19) n;

insert into people (id, auth_user_id, full_name, title, level) values
  ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','Ava Architect','System Architect',6),
  ('00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002','Sam Sample','Superintendent',5),
  ('00000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000003','Cora Finch','Chief Financial Officer',4),
  ('00000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000004','Owen Park','Chief Operations Officer',4),
  ('00000000-0000-0000-0000-000000000005','00000000-0000-0000-0000-000000000005','Dana Reyes','Director of Maintenance',3),
  ('00000000-0000-0000-0000-000000000006','00000000-0000-0000-0000-000000000006','Mike Lowe','Maintenance Manager',3),
  ('00000000-0000-0000-0000-000000000007','00000000-0000-0000-0000-000000000007','Carl Ames','Maintenance Clerk',2),
  ('00000000-0000-0000-0000-000000000008','00000000-0000-0000-0000-000000000008','Sara Kim','Maintenance Specialist',2),
  ('00000000-0000-0000-0000-000000000009','00000000-0000-0000-0000-000000000009','Tia Trustee','Trustee',0),
  ('00000000-0000-0000-0000-000000000010','00000000-0000-0000-0000-000000000010','Paul Ortiz','Purchasing Manager',3),
  ('00000000-0000-0000-0000-000000000011','00000000-0000-0000-0000-000000000011','Tom Vu','HVAC Technician',2),
  ('00000000-0000-0000-0000-000000000012','00000000-0000-0000-0000-000000000012','Ana Cruz','AP Clerk',2),
  ('00000000-0000-0000-0000-000000000013','00000000-0000-0000-0000-000000000013','Tess Torres','AP Manager',3),
  ('00000000-0000-0000-0000-000000000014','00000000-0000-0000-0000-000000000014','Ray Diaz','AP Specialist',2),
  ('00000000-0000-0000-0000-000000000015','00000000-0000-0000-0000-000000000015','Pia Shah','Buyer',2),
  ('00000000-0000-0000-0000-000000000016','00000000-0000-0000-0000-000000000016','Rita Gomez','Facility Rentals Specialist',2),
  ('00000000-0000-0000-0000-000000000017','00000000-0000-0000-0000-000000000017','Rex Hale','Director of Facility Rentals',3),
  ('00000000-0000-0000-0000-000000000018','00000000-0000-0000-0000-000000000018','Cara Lin','Capital Project Manager',3),
  ('00000000-0000-0000-0000-000000000019','00000000-0000-0000-0000-000000000019','Dan Ruiz','Director of Construction',3);

insert into org_units (id, name, kind, reports_to, head_person) values
  ('board','Board of Trustees','board',null,null),
  ('supt','Superintendent','superintendent','board','00000000-0000-0000-0000-000000000002'),
  ('cfo','Chief Financial Officer','chief','supt','00000000-0000-0000-0000-000000000003'),
  ('coo','Chief Operations Officer','chief','supt','00000000-0000-0000-0000-000000000004'),
  ('maintenance','Maintenance','department','coo','00000000-0000-0000-0000-000000000005'),
  ('purchasing','Purchasing','department','cfo','00000000-0000-0000-0000-000000000010'),
  ('accounts_payable','Accounts Payable','department','cfo','00000000-0000-0000-0000-000000000013'),
  ('facility_rentals','Facility Rentals','department','coo','00000000-0000-0000-0000-000000000017'),
  ('construction','Construction and Capital Projects','department','coo','00000000-0000-0000-0000-000000000019');
select _ensure_chiefs();   -- all six chief offices (0015)

insert into department_stacks values ('maintenance','facilities'), ('purchasing','procurement'), ('accounts_payable','finance'), ('facility_rentals','rentals'), ('construction','capital');

insert into role_assignments (person_id, department_id, role, supervisor) values
  ('00000000-0000-0000-0000-000000000005','maintenance','Director','00000000-0000-0000-0000-000000000004'),
  ('00000000-0000-0000-0000-000000000006','maintenance','Manager','00000000-0000-0000-0000-000000000005'),
  ('00000000-0000-0000-0000-000000000007','maintenance','Clerk','00000000-0000-0000-0000-000000000006'),
  ('00000000-0000-0000-0000-000000000008','maintenance','Specialist','00000000-0000-0000-0000-000000000006'),
  ('00000000-0000-0000-0000-000000000011','maintenance','Clerk','00000000-0000-0000-0000-000000000006'),
  ('00000000-0000-0000-0000-000000000010','purchasing','Manager','00000000-0000-0000-0000-000000000003'),
  ('00000000-0000-0000-0000-000000000015','purchasing','Specialist','00000000-0000-0000-0000-000000000010'),
  ('00000000-0000-0000-0000-000000000013','accounts_payable','Manager','00000000-0000-0000-0000-000000000003'),
  ('00000000-0000-0000-0000-000000000012','accounts_payable','Clerk','00000000-0000-0000-0000-000000000013'),
  ('00000000-0000-0000-0000-000000000014','accounts_payable','Specialist','00000000-0000-0000-0000-000000000013'),
  ('00000000-0000-0000-0000-000000000017','facility_rentals','Director','00000000-0000-0000-0000-000000000004'),
  ('00000000-0000-0000-0000-000000000016','facility_rentals','Specialist','00000000-0000-0000-0000-000000000017'),
  ('00000000-0000-0000-0000-000000000019','construction','Director','00000000-0000-0000-0000-000000000004'),
  ('00000000-0000-0000-0000-000000000018','construction','Manager','00000000-0000-0000-0000-000000000019');

-- The CFO is a named approver for district finance settings
insert into authority_rules (action, person_id, note) values
  ('finance.board_threshold.set', '00000000-0000-0000-0000-000000000003', 'CFO, with a board action'),
  ('finance.approval_limit.set',  '00000000-0000-0000-0000-000000000003', 'CFO');

-- Helpers for the tests
\i core/tests/helpers.sql

-- The test district has every stack on: an event goes nowhere when the stack that would act is off (0500)
insert into org_stacks (org_id, stack_id) select 'a0000000-0000-0000-0000-000000000001', stack_id from catalog_departments on conflict do nothing;
