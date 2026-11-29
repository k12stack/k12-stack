-- Applied to the dev project on 2026-11-28 as migration 20261128183828_it_stack_tables.

alter table records drop constraint if exists records_kind_check;
alter table records add constraint records_kind_check
  check (kind = any (array['vendor','item','contract','account_code','asset','location','device']));

alter table requisitions drop constraint if exists requisitions_status_check;
alter table requisitions add constraint requisitions_status_check
  check (status = any (array['Awaiting department approval','Pending approval','PO issued','Returned','Stopped: over budget',
                             'Stopped: contract expired','Stopped: over contract limit','Held: procurement needed']));

alter table requisitions add column if not exists source text;
alter table requisitions add column if not exists dept_approved_by uuid references people(id) deferrable;
alter table requisitions add column if not exists dept_approved_at timestamptz;
alter table requisitions add column if not exists dept_note text;
alter table purchase_orders add column if not exists ordered_by uuid references people(id) deferrable;
alter table purchase_orders add column if not exists ordered_at timestamptz;
alter table purchase_orders add column if not exists order_confirmation text;

create table if not exists capabilities (
  key text primary key,
  app_id text not null,
  area text not null,
  label text not null,
  description text not null,
  sensitive boolean not null default false,
  sort int not null default 0
);
alter table capabilities enable row level security;
create policy capabilities_read on capabilities for select to authenticated using (true);
grant select on capabilities to authenticated, k12_app;

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('technology.ticket.view',        'technology', 'Tickets',    'See tickets',                    'See every IT ticket, its time and supplies.', false, 10),
 ('technology.ticket.create',      'technology', 'Tickets',    'Open tickets for others',        'Open tickets on behalf of staff and students. Anyone can open a ticket for themselves.', false, 11),
 ('technology.ticket.assign',      'technology', 'Tickets',    'Assign and reassign tickets',    'Dispatch tickets to technicians and change priority.', false, 12),
 ('technology.ticket.work',        'technology', 'Tickets',    'Work tickets',                   'Take tickets, change their status and log time.', false, 13),
 ('technology.ticket.close',       'technology', 'Tickets',    'Resolve and close tickets',      'Mark tickets resolved with a resolution note.', false, 14),
 ('technology.supply.use',         'technology', 'Supplies',   'Use supplies on tickets',        'Take supplies from stock onto a ticket. Stock and job cost update automatically.', false, 20),
 ('technology.inventory.adjust',   'technology', 'Supplies',   'Adjust stock and reorder points','Change counts, reorder points and reorder quantities.', false, 21),
 ('technology.device.manage',      'technology', 'Devices',    'Add and edit devices',           'Add devices, change assignments and status.', false, 30),
 ('technology.requisition.submit', 'technology', 'Purchasing', 'Request purchases',              'Start a purchase request for the department.', false, 40),
 ('technology.requisition.approve','technology', 'Purchasing', 'Approve department purchases',   'Approve the department''s purchase requests, within the person''s approval limit.', true, 41),
 ('technology.purchase.place',     'technology', 'Purchasing', 'IT purchasing rights',           'Place orders with vendors on approved purchase orders.', true, 42),
 ('technology.purchase.receive',   'technology', 'Purchasing', 'Receive deliveries',             'Receive orders so stock is restocked and invoices can be matched.', false, 43),
 ('technology.location.view',      'technology', 'Team',       'See where the team is',          'See the location of team members who have chosen to share it.', true, 50),
 ('technology.team.manage',        'technology', 'Team',       'Manage the team''s access',      'Grant or remove these permissions for people below them in the department.', true, 51),
 ('technology.reports.view',       'technology', 'Team',       'See costs and reports',          'See labor and supply cost by ticket, campus and device.', false, 52)
on conflict (key) do nothing;

create table if not exists role_capabilities (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  base text not null,
  capability text not null references capabilities(key) on delete cascade,
  primary key (org_id, base, capability)
);
select _org_table('role_capabilities');
create policy role_capabilities_read on role_capabilities for select to authenticated using ((select current_level()) between 1 and 6);
grant select on role_capabilities to authenticated;

create table if not exists person_capabilities (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  person_id uuid not null references people(id) on delete cascade deferrable,
  capability text not null references capabilities(key) on delete cascade,
  effect text not null check (effect in ('grant', 'deny')),
  reason text,
  granted_by uuid references people(id) deferrable,
  granted_at timestamptz not null default now(),
  ends date,
  unique (org_id, person_id, capability)
);
select _org_table('person_capabilities');
create policy person_capabilities_read on person_capabilities for select to authenticated using ((select current_level()) between 1 and 6);
grant select on person_capabilities to authenticated;

create sequence if not exists it_seq start 1001;
grant usage, select on sequence it_seq to k12_app;

create table if not exists it_tickets (
  id text primary key default ('IT-' || nextval('it_seq')),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  title text not null,
  detail text,
  category text not null default 'Device',
  priority text not null default 'Medium' check (priority in ('Low', 'Medium', 'High', 'Critical')),
  status text not null default 'New' check (status in ('New', 'Assigned', 'In progress', 'Waiting on parts', 'Waiting on requester', 'Resolved', 'Closed')),
  location uuid references records(id) deferrable,
  room text,
  device uuid references records(id) deferrable,
  requester text,
  requester_person uuid references people(id) deferrable,
  assigned_to uuid references people(id) deferrable,
  channel text default 'Web form',
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now(),
  due_at timestamptz,
  resolved_at timestamptz,
  resolution text,
  note text,
  trace bigint references events(id) deferrable
);
select _org_table('it_tickets');
create index if not exists it_tickets_status on it_tickets (org_id, status);
create policy it_tickets_staff on it_tickets for select to authenticated using ((select current_level()) between 1 and 5);
grant select on it_tickets to authenticated;

create table if not exists it_ticket_supplies (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  ticket text not null references it_tickets(id) on delete cascade deferrable,
  item uuid not null references records(id) deferrable,
  location uuid not null references records(id) deferrable,
  qty numeric not null check (qty > 0),
  unit_cost numeric not null default 0,
  used_by uuid references people(id) deferrable,
  used_at timestamptz not null default now(),
  trace bigint references events(id) deferrable
);
select _org_table('it_ticket_supplies');
create policy it_ticket_supplies_staff on it_ticket_supplies for select to authenticated using ((select current_level()) between 1 and 5);
grant select on it_ticket_supplies to authenticated;

create table if not exists it_time_entries (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  ticket text not null references it_tickets(id) on delete cascade deferrable,
  person_id uuid not null references people(id) deferrable,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  minutes numeric,
  rate numeric,
  note text
);
select _org_table('it_time_entries');
create policy it_time_entries_staff on it_time_entries for select to authenticated using ((select current_level()) between 1 and 5);
grant select on it_time_entries to authenticated;

create table if not exists requisition_lines (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  requisition text not null references requisitions(id) on delete cascade deferrable,
  item uuid references records(id) deferrable,
  location uuid references records(id) deferrable,
  qty numeric not null check (qty > 0),
  unit_cost numeric not null default 0,
  received_qty numeric not null default 0
);
select _org_table('requisition_lines');
create policy requisition_lines_staff on requisition_lines for select to authenticated using ((select current_level()) between 1 and 5);
grant select on requisition_lines to authenticated;

create table if not exists recommendations (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  subject_kind text not null,
  subject_id text not null,
  stage text not null,
  verdict text not null,
  tone text not null check (tone in ('ok', 'warn', 'bad')),
  summary text not null,
  reasons jsonb not null default '[]',
  computed_at timestamptz not null default now(),
  decided_by uuid references people(id) deferrable,
  decided_at timestamptz,
  decision text,
  followed boolean,
  decision_note text,
  unique (org_id, subject_kind, subject_id, stage)
);
select _org_table('recommendations');
create policy recommendations_staff on recommendations for select to authenticated using ((select current_level()) between 1 and 5);
grant select on recommendations to authenticated;

create table if not exists staff_locations (
  person_id uuid primary key references people(id) on delete cascade deferrable,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  sharing boolean not null default false,
  sharing_until timestamptz,
  lat double precision,
  lng double precision,
  accuracy_m numeric,
  source text,
  updated_at timestamptz
);
select _org_table('staff_locations');
create policy staff_locations_self on staff_locations for select to authenticated using (person_id = (select current_person_id()));
grant select on staff_locations to authenticated;
