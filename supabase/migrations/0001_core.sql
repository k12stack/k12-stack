-- K12 Stack Core schema (Postgres / Supabase)
-- Identity, org units, roles and authority, events, documents, tasks, and a hash-chained audit log.
-- Row-level security is on for every table. Policies here are a safe starting point; tighten per stack.

create extension if not exists pgcrypto with schema extensions;

-- People and levels (0 Trustee ... 5 Superintendent, 6 System Architect)
create table people (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid unique references auth.users(id) on delete set null,
  full_name text not null,
  title text,
  level int not null default 2 check (level between 0 and 6),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create or replace function current_person_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from people where auth_user_id = auth.uid() and active
$$;

create or replace function current_level() returns int
language sql stable security definer set search_path = public as $$
  select level from people where auth_user_id = auth.uid() and active
$$;

-- Org units: chiefs, departments, the board. Departments move between chiefs; stacks do not.
create table org_units (
  id text primary key,
  name text not null,
  kind text not null check (kind in ('board','superintendent','chief','department')),
  reports_to text references org_units(id),
  head_person uuid references people(id),
  created_at timestamptz not null default now()
);

create table stacks (
  id text primary key,
  name text not null
);

create table department_stacks (
  department_id text references org_units(id) on delete cascade,
  stack_id text references stacks(id) on delete cascade,
  primary key (department_id, stack_id)
);

-- Role catalog: every role works at the level of one of five base roles
create table roles (
  name text primary key,
  base text not null check (base in ('Clerk','Specialist','Manager','Assistant Director','Director')),
  approval_limit numeric(14,2),               -- null = base default; set by the CFO
  is_base boolean not null default false
);

create table role_assignments (
  id uuid primary key default gen_random_uuid(),
  person_id uuid not null references people(id) on delete cascade,
  department_id text not null references org_units(id) on delete cascade,
  role text not null references roles(name),
  supervisor uuid references people(id),
  starts date not null default current_date,
  ends date,
  assigned_by uuid references people(id),
  unique (person_id, department_id)
);

-- Who may take each official action (checked on the server, never only in the UI)
create table authority_rules (
  action text not null,                       -- e.g. 'payroll.approve', 'board.agenda.approve'
  person_id uuid references people(id),       -- a named approver, or
  role_min text,                              -- a minimum department role, or
  level_min int,                              -- a minimum level
  note text,
  check (person_id is not null or role_min is not null or level_min is not null)
);

-- Events: how stacks talk to each other
create table events (
  id bigserial primary key,
  name text not null,                         -- 'procurement.contract.limit_reached'
  stack text not null,
  payload jsonb not null default '{}',
  actor uuid references people(id),
  caused_by bigint references events(id),     -- the trace: why this happened
  created_at timestamptz not null default now()
);
create index on events (name, created_at desc);

-- Documents: file once, reuse everywhere
create table documents (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  kind text not null,                         -- 'board_minutes','contract','form_1295','policy',...
  sha256 text not null,
  storage_path text,                          -- Supabase Storage path
  links jsonb not null default '[]',          -- records this document supports
  reuse_count int not null default 0,
  created_by uuid references people(id),
  created_at timestamptz not null default now()
);

-- Tasks: one engine for public information requests, board questions, trustee requests and more
create table tasks (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('public_information','board_question','trustee_request','other')),
  title text not null,
  details text,
  requestor text,
  received date not null default current_date,
  due date,
  status text not null default 'Open',
  created_by uuid references people(id),
  created_at timestamptz not null default now()
);

create table task_assignments (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references tasks(id) on delete cascade,
  assignee uuid not null references people(id),
  parent_id uuid references task_assignments(id),   -- set when delegated
  status text not null default 'Assigned'
    check (status in ('Assigned','Delegated','Records submitted','Nothing responsive','Done')),
  records_found int,
  note text,
  assigned_by uuid references people(id),
  assigned_at timestamptz not null default now(),
  completed_at timestamptz
);

-- Audit log: append-only, each row hashes the one before it
create table audit_log (
  id bigserial primary key,
  at timestamptz not null default now(),
  actor uuid references people(id),
  action text not null,
  outcome text not null check (outcome in ('Allowed','Denied')),
  detail text,
  prev_hash text,
  hash text
);

create or replace function audit_chain() returns trigger language plpgsql as $$
declare prev text;
begin
  perform pg_advisory_xact_lock(4242);
  select hash into prev from audit_log order by id desc limit 1;
  new.prev_hash := coalesce(prev, '');
  new.hash := encode(extensions.digest(new.prev_hash || new.at::text || coalesce(new.actor::text,'') || new.action || new.outcome || coalesce(new.detail,''), 'sha256'), 'hex');
  return new;
end $$;
create trigger audit_chain_before_insert before insert on audit_log for each row execute function audit_chain();

create or replace function audit_no_change() returns trigger language plpgsql as $$
begin raise exception 'The audit log is append-only'; end $$;
create trigger audit_no_update before update or delete on audit_log for each row execute function audit_no_change();

-- Row-level security
alter table people enable row level security;
alter table org_units enable row level security;
alter table stacks enable row level security;
alter table department_stacks enable row level security;
alter table roles enable row level security;
alter table role_assignments enable row level security;
alter table authority_rules enable row level security;
alter table events enable row level security;
alter table documents enable row level security;
alter table tasks enable row level security;
alter table task_assignments enable row level security;
alter table audit_log enable row level security;

-- Signed-in staff can read the org structure and role catalog (names and titles, no records)
create policy read_org on org_units for select to authenticated using (true);
create policy read_stacks on stacks for select to authenticated using (true);
create policy read_dept_stacks on department_stacks for select to authenticated using (true);
create policy read_roles on roles for select to authenticated using (true);
create policy read_people on people for select to authenticated using (current_level() >= 1);

-- Tasks: you see a task if you created it or are assigned to it.
-- Helper functions bypass RLS so the policies don't call each other in a loop.
create or replace function on_task(t uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from task_assignments a where a.task_id = t and a.assignee = current_person_id())
      or exists (select 1 from tasks k where k.id = t and k.created_by = current_person_id())
$$;
create policy tasks_visible on tasks for select to authenticated using (on_task(id));
create policy assignments_visible on task_assignments for select to authenticated using (on_task(task_id));
create policy assignee_updates_own on task_assignments for update to authenticated
  using (assignee = current_person_id()) with check (assignee = current_person_id());

-- The audit log: readable by the System Architect; inserts happen through server functions
create policy audit_read_architect on audit_log for select to authenticated using (current_level() = 6);

-- Starter data
insert into roles (name, base, is_base) values
  ('Clerk','Clerk',true),('Specialist','Specialist',true),('Manager','Manager',true),
  ('Assistant Director','Assistant Director',true),('Director','Director',true);

insert into stacks (id, name) values
  ('finance','Finance'),('people','People'),('procurement','Procurement'),('facilities','Facilities'),
  ('capital','Capital Projects'),('transportation','Transportation'),('nutrition','Child Nutrition'),
  ('technology','Technology'),('governance','Governance'),('student','Student'),('learning','Learning'),('safety','Safety');
