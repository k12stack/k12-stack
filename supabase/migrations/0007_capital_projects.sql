-- K12 Stack build step 3d: Capital Projects stack, phase 1 of the Kahua replacement plan.
-- Programs (a bond election), funding sources (propositions, bond series, grants), projects with their
-- delivery method (Gov't Code 2269), budgets by cost code and funding source, and commitments drawn from
-- Procurement (contracts and POs) with actuals from Finance payments. No copies: vendors, contracts, POs,
-- invoices and payments stay in their stacks; Capital Projects tags them to a project line.

insert into settings (key, value, basis) values
  ('capital_delivery_methods', '["Competitive sealed proposals","Construction manager at risk","Construction manager agent","Design-build","Job order contracting","Competitive bidding","Cooperative purchasing"]',
   'Gov''t Code 2269 delivery methods, plus competitive bidding and cooperatives (TEC 44.031).');
update settings set value = value || '{"capital":"construction"}' where key = 'departments';

-- ===========================================================================
-- 1. Programs, funding sources, cost codes
-- ===========================================================================
create table capital_programs (
  id text primary key,                                  -- '2023-BOND'
  name text not null,
  kind text not null check (kind in ('Bond','Capital fund','Grant program','Other')),
  election_date date,
  board_action text not null,                           -- order calling the election, or the board approval
  created_by uuid references people(id),
  created_at timestamptz not null default now()
);

create table funding_sources (
  id text primary key,                                  -- '2023-A'
  program text not null references capital_programs(id),
  name text not null,                                   -- 'Proposition A: schools and facilities'
  kind text not null check (kind in ('Bond proposition','Grant','Fund balance','Other')),
  authorized numeric(16,2) not null check (authorized >= 0),   -- voter-authorized or awarded amount
  purpose text not null,                                -- what the money may be spent on (proposition language)
  account uuid references records(id)                   -- Finance account code it posts to
);

-- Bonds sold under a proposition. Money is available to commit as series are sold.
create table bond_series (
  id text primary key,                                  -- '2024A'
  funding_source text not null references funding_sources(id),
  sale_date date not null,
  par_amount numeric(16,2) not null check (par_amount > 0),
  note text
);

create table cost_codes (
  code text primary key,                                -- '02-100'
  name text not null,
  category text not null check (category in ('Soft costs','Construction','FF&E','Technology','Contingency','Other'))
);
insert into cost_codes (code, name, category) values
  ('01-100','Architect and engineering','Soft costs'), ('01-200','Testing, inspection, surveys','Soft costs'),
  ('01-300','Program and construction management','Soft costs'), ('02-100','Construction contract','Construction'),
  ('02-200','Site work and utilities','Construction'), ('03-100','Furniture and equipment','FF&E'),
  ('04-100','Technology and security systems','Technology'), ('09-100','Owner contingency','Contingency');

-- ===========================================================================
-- 2. Projects and budgets
-- ===========================================================================
create sequence cp_seq start 100;

create table capital_projects (
  id text primary key default 'CP-' || nextval('cp_seq'),
  program text not null references capital_programs(id),
  name text not null,
  location uuid references records(id),                 -- campus (Core location)
  delivery_method text not null,
  phase text not null default 'Planning' check (phase in ('Planning','Design','Procurement','Construction','Closeout','Complete')),
  manager uuid references people(id),
  starts date,
  substantial_completion date,                          -- target, e.g. before the first day of school
  created_by uuid references people(id),
  created_at timestamptz not null default now()
);

create table project_budget (
  project text not null references capital_projects(id),
  cost_code text not null references cost_codes(code),
  funding_source text not null references funding_sources(id),
  amount numeric(16,2) not null check (amount >= 0),
  primary key (project, cost_code, funding_source)
);

-- Every change to a budget line, original or transfer, with who and why
create table budget_changes (
  id bigserial primary key,
  project text not null references capital_projects(id),
  cost_code text not null references cost_codes(code),
  funding_source text not null references funding_sources(id),
  delta numeric(16,2) not null,
  kind text not null check (kind in ('Original','Transfer','Amendment')),
  reason text not null,
  pair bigint references budget_changes(id),            -- the other half of a transfer
  approved_by uuid references people(id),
  trace bigint references events(id),
  created_at timestamptz not null default now()
);

-- ===========================================================================
-- 3. Commitments and actuals (from Procurement and Finance)
-- ===========================================================================
alter table requisitions add column capital_project text references capital_projects(id),
                         add column cost_code text references cost_codes(code),
                         add column funding_source text references funding_sources(id);

create table project_commitments (
  id bigserial primary key,
  project text not null references capital_projects(id),
  cost_code text not null references cost_codes(code),
  funding_source text not null references funding_sources(id),
  amount numeric(16,2) not null check (amount > 0),
  contract uuid references records(id),                 -- a board-approved contract allocated to this line, or
  po text references purchase_orders(id),               -- a PO issued for this line
  note text,
  created_by uuid references people(id),
  trace bigint references events(id),
  created_at timestamptz not null default now(),
  check ((contract is null) <> (po is null))
);

create table project_actuals (
  id bigserial primary key,
  project text not null references capital_projects(id),
  cost_code text not null references cost_codes(code),
  funding_source text not null references funding_sources(id),
  amount numeric(16,2) not null,
  invoice text references invoices(id),
  trace bigint references events(id),
  created_at timestamptz not null default now()
);

-- Budget, committed, spent and what's left, per project line. Every number clicks through to its rows.
create or replace view project_cost_summary with (security_invoker = true) as
  select b.project, b.cost_code, b.funding_source, b.amount as budget,
    coalesce((select sum(amount) from project_commitments c where c.project = b.project and c.cost_code = b.cost_code and c.funding_source = b.funding_source), 0) as committed,
    coalesce((select sum(amount) from project_actuals a where a.project = b.project and a.cost_code = b.cost_code and a.funding_source = b.funding_source), 0) as spent,
    b.amount - coalesce((select sum(amount) from project_commitments c where c.project = b.project and c.cost_code = b.cost_code and c.funding_source = b.funding_source), 0) as uncommitted
  from project_budget b;

-- Program view by funding source: authorized, sold, budgeted, committed, spent
create or replace view program_summary with (security_invoker = true) as
  select f.program, f.id as funding_source, f.name, f.authorized,
    coalesce((select sum(par_amount) from bond_series s where s.funding_source = f.id), 0) as sold,
    coalesce((select sum(amount) from project_budget b where b.funding_source = f.id), 0) as budgeted,
    coalesce((select sum(amount) from project_commitments c where c.funding_source = f.id), 0) as committed,
    coalesce((select sum(amount) from project_actuals a where a.funding_source = f.id), 0) as spent
  from funding_sources f;

do $$ declare t text; begin
  foreach t in array array['capital_programs','funding_sources','bond_series','cost_codes','capital_projects','project_budget',
                           'budget_changes','project_commitments','project_actuals'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (current_level() between 1 and 5)', t || '_staff', t);
  end loop;
end $$;

-- ===========================================================================
-- 4. Functions
-- ===========================================================================
create or replace function line_uncommitted(p_project text, p_cost_code text, p_fund text) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select amount from project_budget where project = p_project and cost_code = p_cost_code and funding_source = p_fund), 0)
       - coalesce((select sum(amount) from project_commitments where project = p_project and cost_code = p_cost_code and funding_source = p_fund), 0)
$$;

create or replace function save_capital_program(p_id text, p_name text, p_kind text, p_board_action text, p_election_date date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('capital.program.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_board_action), '') = '' then return refuse('capital.program.save', 'A program needs the board action behind it.', p_id); end if;
  insert into capital_programs (id, name, kind, election_date, board_action, created_by)
    values (p_id, p_name, p_kind, p_election_date, p_board_action, current_person_id())
    on conflict (id) do update set name = excluded.name, kind = excluded.kind, election_date = excluded.election_date, board_action = excluded.board_action;
  return a;
end $$;

create or replace function save_funding_source(p_id text, p_program text, p_name text, p_kind text, p_authorized numeric,
                                               p_purpose text, p_account_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; budgeted numeric;
begin
  a := authorize('capital.funding.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select coalesce(sum(amount), 0) into budgeted from project_budget where funding_source = p_id;
  if p_authorized < budgeted then
    return refuse('capital.funding.save', format('$%s is already budgeted from this source.', to_char(budgeted, 'FM999,999,999,990')), p_id);
  end if;
  insert into funding_sources (id, program, name, kind, authorized, purpose, account)
    values (p_id, p_program, p_name, p_kind, p_authorized, p_purpose, record_id('account_code', p_account_key))
    on conflict (id) do update set name = excluded.name, kind = excluded.kind, authorized = excluded.authorized,
      purpose = excluded.purpose, account = excluded.account;
  return a;
end $$;

create or replace function record_bond_sale(p_id text, p_funding_source text, p_sale_date date, p_par numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; f funding_sources; sold numeric;
begin
  a := authorize('capital.funding.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into f from funding_sources where id = p_funding_source;
  select coalesce(sum(par_amount), 0) into sold from bond_series where funding_source = p_funding_source;
  if sold + p_par > f.authorized then
    return refuse('capital.funding.save', 'Bonds sold can''t exceed what voters authorized for the proposition.', p_id);
  end if;
  insert into bond_series (id, funding_source, sale_date, par_amount, note) values (p_id, p_funding_source, p_sale_date, p_par, p_note);
  perform _publish('capital.bonds.sold', jsonb_build_object('series', p_id, 'par', p_par), null);
  return a;
end $$;

create or replace function save_capital_project(p_program text, p_name text, p_location_key text, p_delivery_method text,
  p_manager uuid default null, p_starts date default null, p_substantial_completion date default null, p_id text default null,
  p_phase text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pid text;
begin
  a := authorize('capital.project.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from settings, jsonb_array_elements_text(value) m where key = 'capital_delivery_methods' and m = p_delivery_method) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a delivery method from the list (Gov''t Code 2269).');
  end if;
  if p_id is null then
    insert into capital_projects (program, name, location, delivery_method, manager, starts, substantial_completion, created_by)
      values (p_program, p_name, record_id('location', p_location_key), p_delivery_method, p_manager, p_starts, p_substantial_completion, current_person_id())
      returning id into pid;
    perform _publish('capital.project.created', jsonb_build_object('project', pid), null);
  else
    update capital_projects set name = p_name, location = record_id('location', p_location_key), delivery_method = p_delivery_method,
      manager = coalesce(p_manager, manager), starts = coalesce(p_starts, starts),
      substantial_completion = coalesce(p_substantial_completion, substantial_completion), phase = coalesce(p_phase, phase)
      where id = p_id returning id into pid;
    if pid is null then raise exception 'No project %', p_id; end if;
  end if;
  return a || jsonb_build_object('id', pid);
end $$;

-- Set a budget line. A source can't be budgeted past what it authorizes.
create or replace function set_project_budget(p_project text, p_cost_code text, p_fund text, p_amount numeric, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; f funding_sources; cur numeric; other numeric; ev bigint;
begin
  a := authorize('capital.budget.set', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give a reason for the budget.'); end if;
  select * into f from funding_sources where id = p_fund;
  if f.program is distinct from (select program from capital_projects where id = p_project) then
    return refuse('capital.budget.set', 'That funding source belongs to a different program.', p_project);
  end if;
  select coalesce(amount, 0) into cur from project_budget where project = p_project and cost_code = p_cost_code and funding_source = p_fund;
  cur := coalesce(cur, 0);
  select coalesce(sum(amount), 0) into other from project_budget where funding_source = p_fund and not (project = p_project and cost_code = p_cost_code);
  if other + p_amount > f.authorized then
    return refuse('capital.budget.set', format('That would budget $%s from %s, over its $%s authorization.',
      to_char(other + p_amount, 'FM999,999,999,990'), f.name, to_char(f.authorized, 'FM999,999,999,990')), p_project);
  end if;
  if p_amount < (select coalesce(sum(amount), 0) from project_commitments where project = p_project and cost_code = p_cost_code and funding_source = p_fund) then
    return refuse('capital.budget.set', 'A budget line can''t go below what is already committed.', p_project);
  end if;
  insert into project_budget (project, cost_code, funding_source, amount) values (p_project, p_cost_code, p_fund, p_amount)
    on conflict (project, cost_code, funding_source) do update set amount = excluded.amount;
  ev := _publish('capital.budget.set', jsonb_build_object('project', p_project, 'cost_code', p_cost_code, 'fund', p_fund, 'amount', p_amount), null);
  insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, approved_by, trace)
    values (p_project, p_cost_code, p_fund, p_amount - cur, case when cur = 0 then 'Original' else 'Amendment' end, p_reason, current_person_id(), ev);
  return a;
end $$;

-- Move money between lines of one project (same funding source: proposition money stays with its purpose).
create or replace function transfer_project_budget(p_project text, p_from_code text, p_to_code text, p_fund text, p_amount numeric, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c1 bigint; c2 bigint; ev bigint;
begin
  if p_amount <= 0 or p_from_code = p_to_code then return jsonb_build_object('allowed', false, 'reason', 'Move a positive amount between two different lines.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give a reason for the transfer.'); end if;
  a := authorize('capital.budget.transfer', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if line_uncommitted(p_project, p_from_code, p_fund) < p_amount then
    return refuse('capital.budget.transfer', format('Only $%s is uncommitted on %s.', to_char(line_uncommitted(p_project, p_from_code, p_fund), 'FM999,999,999,990.00'), p_from_code), p_project);
  end if;
  update project_budget set amount = amount - p_amount where project = p_project and cost_code = p_from_code and funding_source = p_fund;
  insert into project_budget (project, cost_code, funding_source, amount) values (p_project, p_to_code, p_fund, p_amount)
    on conflict (project, cost_code, funding_source) do update set amount = project_budget.amount + excluded.amount;
  ev := _publish('capital.budget.transferred', jsonb_build_object('project', p_project, 'from', p_from_code, 'to', p_to_code, 'amount', p_amount), null);
  insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, approved_by, trace)
    values (p_project, p_from_code, p_fund, -p_amount, 'Transfer', p_reason, current_person_id(), ev) returning id into c1;
  insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, pair, approved_by, trace)
    values (p_project, p_to_code, p_fund, p_amount, 'Transfer', p_reason, c1, current_person_id(), ev) returning id into c2;
  update budget_changes set pair = c2 where id = c1;
  return a;
end $$;

-- Request a purchase for a project line: the line must have room, then the normal requisition checks run.
create or replace function submit_capital_requisition(p_project text, p_cost_code text, p_fund text, p_title text,
                                                      p_account_key text, p_vendor_key text, p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; room numeric := line_uncommitted(p_project, p_cost_code, p_fund);
begin
  if room < p_amount then
    return refuse('capital.requisition.submit', format('Only $%s is uncommitted on %s for this project.', to_char(room, 'FM999,999,999,990.00'), p_cost_code), p_project);
  end if;
  r := submit_requisition(p_title, dept_for('capital'), p_account_key, p_vendor_key, p_amount);
  if r ? 'id' then
    update requisitions set capital_project = p_project, cost_code = p_cost_code, funding_source = p_fund where id = r ->> 'id';
  end if;
  return r;
end $$;

-- Allocate part of a board-approved contract to a project line (a CMAR GMP, an A/E contract).
create or replace function commit_contract_to_project(p_contract_key text, p_project text, p_cost_code text, p_fund text,
                                                      p_amount numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; k uuid := record_id('contract', p_contract_key); room numeric; allocated numeric; ev bigint;
begin
  a := authorize('capital.commitment.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (select ends from contract_terms where contract = k) < current_date then
    return refuse('capital.commitment.save', 'That contract has ended.', p_contract_key);
  end if;
  select coalesce(sum(amount), 0) into allocated from project_commitments where contract = k;
  room := (select nte - spent_before from contract_terms where contract = k) - allocated;
  if p_amount > room then
    return refuse('capital.commitment.save', format('Only $%s of the contract''s board-approved amount is unallocated.', to_char(room, 'FM999,999,999,990.00')), p_contract_key);
  end if;
  if line_uncommitted(p_project, p_cost_code, p_fund) < p_amount then
    return refuse('capital.commitment.save', format('Only $%s is uncommitted on %s for this project.', to_char(line_uncommitted(p_project, p_cost_code, p_fund), 'FM999,999,999,990.00'), p_cost_code), p_project);
  end if;
  ev := _publish('capital.commitment.made', jsonb_build_object('project', p_project, 'contract', p_contract_key, 'amount', p_amount), null);
  insert into project_commitments (project, cost_code, funding_source, amount, contract, note, created_by, trace)
    values (p_project, p_cost_code, p_fund, p_amount, k, p_note, current_person_id(), ev);
  return a;
end $$;

-- Handlers: a PO for a project line becomes a commitment; its payment becomes an actual.
create or replace function capital_on_po_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; q requisitions;
begin
  select * into e from events where id = p_event;
  select * into q from requisitions where id = e.payload ->> 'requisition';
  if q.capital_project is null then return; end if;
  insert into project_commitments (project, cost_code, funding_source, amount, po, created_by, trace)
    values (q.capital_project, q.cost_code, q.funding_source, (e.payload ->> 'amount')::numeric, e.payload ->> 'po', q.approved_by, p_event);
end $$;

create or replace function capital_on_payment_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  insert into project_actuals (project, cost_code, funding_source, amount, invoice, trace)
    select q.capital_project, q.cost_code, q.funding_source, i.pay_amount, i.id, p_event
    from invoices i join purchase_orders p on p.id = i.po join requisitions q on q.id = p.requisition
    where i.run = e.payload ->> 'run' and q.capital_project is not null;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('capital', 'procurement.po.released', 'Commit project POs to their budget line', 'capital_on_po_released'),
  ('capital', 'finance.payment.released', 'Record project actuals', 'capital_on_payment_released');

insert into authority_rules (action, role_min, note) values
  ('capital.program.save', 'Director', 'Construction / capital programs'),
  ('capital.funding.save', 'Director', 'Funding sources and bond sales'),
  ('capital.project.save', 'Manager', 'Projects'),
  ('capital.budget.set', 'Director', 'Original budgets and amendments'),
  ('capital.budget.transfer', 'Manager', 'Transfers between a project''s lines; the project total and funding source don''t change'),
  ('capital.commitment.save', 'Director', 'Allocating board-approved contracts to projects');

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname = any(array['line_uncommitted','save_capital_program','save_funding_source',
             'record_bond_sale','save_capital_project','set_project_budget','transfer_project_budget','submit_capital_requisition',
             'commit_contract_to_project','capital_on_po_released','capital_on_payment_released']) loop
    execute format('revoke execute on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke execute on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke execute on function %s from authenticated', f); end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
grant execute on function
  line_uncommitted(text, text, text), save_capital_program(text, text, text, text, date),
  save_funding_source(text, text, text, text, numeric, text, text), record_bond_sale(text, text, date, numeric, text),
  save_capital_project(text, text, text, text, uuid, date, date, text, text),
  set_project_budget(text, text, text, numeric, text), transfer_project_budget(text, text, text, text, numeric, text),
  submit_capital_requisition(text, text, text, text, text, text, numeric),
  commit_contract_to_project(text, text, text, text, numeric, text)
to authenticated;
