-- K12 Stack: Project Management phase 2. The construction side of a bond program, replacing a construction
-- management system such as Kahua: contracts with retainage, schedules of values, change orders, pay applications
-- that become Accounts Payable invoices, retainage release and final acceptance, RFIs and submittals, the monthly
-- board report, and an opt-in public bond dashboard.
--
-- Rules built in (check the district's own policy before relying on them):
--   Tex. Educ. Code 44.0411   Change orders. On a contract of $1 million or more, change orders may not increase the
--                             original price by more than 25 percent; a contract under $1 million that change orders
--                             push to $1 million or more may then grow by at most 25 percent of the original price.
--                             The board may give an administrative official general authority to approve them.
--   CV(LOCAL) (FBISD, adopted 11/17/2025)  The Superintendent or designee approves change orders and budget
--                             adjustments that keep the project within its Board-approved budget; anything that raises
--                             the project budget needs the Board first. Both are reported to the Board monthly.
--                             Final payment only after the work is complete and accepted.
--   Gov't Code 2252.032/.033  Retainage on public works contracts of $400,000 or more: at most 10 percent under
--                             $5 million, 5 percent at $5 million or more; none held after completion except over a
--                             bona fide dispute, with written notice.
--   Gov't Code 2251.021       Prompt payment: overdue on the 31st day after the later of delivery, completion or invoice.

-- ===========================================================================
-- 1. Settings and approvers
-- ===========================================================================
insert into settings (key, value, basis) values
  ('prompt_pay_days', '30', 'Days to pay after the later of delivery, completion or invoice (Gov''t Code 2251.021: overdue on day 31).'),
  ('public_bond_dashboard', 'false', 'Publish program and project totals on a public page anyone can open, with no sign-in.')
on conflict (key) do nothing;
update settings s set category = m.category, label = m.label, value_type = m.vtype, owner = m.owner, min_value = m.mn, max_value = m.mx
from (values ('prompt_pay_days','Finance','Days to pay invoices','number','cfo',1::numeric,45::numeric),
             ('public_bond_dashboard','Capital','Public bond dashboard','boolean','architect',null,null)) m(key, category, label, vtype, owner, mn, mx)
where s.key = m.key;

insert into authority_rules (action, role_min, note) values
  ('capital.change_order.approve', 'Director', 'Superintendent or designee within the Board-approved project budget (CV(LOCAL)); Board first if the budget grows'),
  ('capital.sov.save', 'Manager', 'Schedules of values'),
  ('capital.pay_app.certify', 'Manager', 'Certifies the work billed is in place (owner''s representative)'),
  ('capital.pay_app.approve', 'Director', 'Approves a certified pay application; Accounts Payable then pays it'),
  ('capital.retainage.release', 'Director', 'Releases retainage at substantial or final completion (Gov''t Code 2252.032)'),
  ('capital.final_acceptance', 'Director', 'Superintendent or designee accepts the work before final payment (CV(LOCAL))');

-- Deduct change orders are negative commitments
alter table project_commitments drop constraint if exists project_commitments_amount_check;
alter table project_commitments add constraint project_commitments_amount_check check (amount <> 0);

create or replace function capital_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), -1) between 1 and 5 and person_rank(current_person_id(), dept_for('capital')) >= 1
$$;
create or replace function money_text(n numeric) returns text language sql immutable as $$ select '$' || to_char(n, 'FM999,999,999,990.00') $$;

-- ===========================================================================
-- 2. Construction contracts and schedules of values
-- ===========================================================================
create sequence cc_seq start 100;
create table construction_contracts (
  id text primary key default 'CC-' || nextval('cc_seq'),
  project text not null references capital_projects(id),
  contract uuid not null references records(id),
  vendor uuid not null references records(id),
  kind text not null check (kind in ('Construction','Professional services')),
  original_amount numeric(16,2) not null check (original_amount > 0),
  retainage_pct numeric(5,2) not null default 0 check (retainage_pct between 0 and 10),
  cost_code text not null references cost_codes(code),
  funding_source text not null references funding_sources(id),
  status text not null default 'Active' check (status in ('Active','Substantially complete','Final accepted','Closed')),
  substantial_completion_on date,
  accepted_on date,
  accepted_by uuid references people(id),
  sbe_goal_pct numeric(5,2) check (sbe_goal_pct between 0 and 100),
  created_by uuid references people(id),
  created_at timestamptz not null default now(),
  unique (project, contract)
);

create table sov_lines (
  id bigserial primary key,
  cc text not null references construction_contracts(id),
  line_no int not null,
  description text not null,
  cost_code text not null references cost_codes(code),
  scheduled_value numeric(16,2) not null,
  change_order text,
  unique (cc, line_no)
);

create or replace function retainage_limit(p_kind text, p_amount numeric) returns numeric
language sql immutable as $$
  select case when p_kind <> 'Construction' or p_amount < 400000 then 10 when p_amount < 5000000 then 10 else 5 end
$$;

create or replace function register_construction_contract(p_project text, p_contract_key text, p_kind text, p_amount numeric,
  p_retainage_pct numeric, p_cost_code text, p_fund text, p_sbe_goal numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; k uuid := record_id('contract', p_contract_key); t contract_terms; lim numeric; r jsonb; cid text;
begin
  a := authorize('capital.commitment.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from contract_terms where contract = k;
  if not found then return refuse('capital.contract.register', 'Load the contract in Purchasing first.', p_contract_key); end if;
  lim := retainage_limit(p_kind, p_amount);
  if coalesce(p_retainage_pct, 0) > lim then
    return refuse('capital.contract.register', format('Retainage on a %s contract of %s may not exceed %s%% (Gov''t Code 2252.032).',
                  lower(p_kind), money_text(p_amount), lim), p_contract_key);
  end if;
  if exists (select 1 from construction_contracts where project = p_project and contract = k) then
    return jsonb_build_object('allowed', false, 'reason', 'That contract is already set up on this project.');
  end if;
  if not exists (select 1 from project_commitments where project = p_project and contract = k) then
    r := commit_contract_to_project(p_contract_key, p_project, p_cost_code, p_fund, p_amount, 'Original contract');
    if not (r ->> 'allowed')::boolean then return r; end if;
  end if;
  insert into construction_contracts (project, contract, vendor, kind, original_amount, retainage_pct, cost_code, funding_source, sbe_goal_pct, created_by)
    values (p_project, k, t.vendor, p_kind, p_amount, coalesce(p_retainage_pct, 0), p_cost_code, p_fund, p_sbe_goal, current_person_id())
    returning id into cid;
  perform write_audit('capital.contract.register', 'Allowed', format('%s %s on %s, %s', cid, p_contract_key, p_project, money_text(p_amount)));
  return jsonb_build_object('allowed', true, 'id', cid);
end $$;

-- Lines: [{"description": "...", "cost_code": "02-100", "value": 1000}]. Replaces the original lines until the first pay application.
create or replace function save_schedule_of_values(p_cc text, p_lines jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c construction_contracts; total numeric; ln jsonb; n int := 0;
begin
  select * into c from construction_contracts where id = p_cc;
  if not found then raise exception 'No contract %', p_cc; end if;
  a := authorize('capital.sov.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if exists (select 1 from pay_apps where cc = p_cc and status <> 'Returned') then
    return jsonb_build_object('allowed', false, 'reason', 'Billing has started. Change the schedule of values with a change order.');
  end if;
  select coalesce(sum((x ->> 'value')::numeric), 0) into total from jsonb_array_elements(p_lines) x;
  if total <> c.original_amount then
    return jsonb_build_object('allowed', false, 'reason', format('The lines add up to %s; the contract is %s.', money_text(total), money_text(c.original_amount)));
  end if;
  delete from sov_lines where cc = p_cc and change_order is null;
  for ln in select * from jsonb_array_elements(p_lines) loop
    n := n + 1;
    insert into sov_lines (cc, line_no, description, cost_code, scheduled_value)
      values (p_cc, n, ln ->> 'description', coalesce(ln ->> 'cost_code', c.cost_code), (ln ->> 'value')::numeric);
  end loop;
  return jsonb_build_object('allowed', true, 'lines', n);
end $$;

-- ===========================================================================
-- 3. Change orders
-- ===========================================================================
create sequence co_seq start 300;
create table change_orders (
  id text primary key default 'CO-' || nextval('co_seq'),
  cc text not null references construction_contracts(id),
  project text not null references capital_projects(id),
  number int not null,
  title text not null,
  reason text not null check (reason in ('Owner request','Unforeseen condition','Design error or omission','Code or regulatory','Value engineering','Allowance reconciliation')),
  description text,
  amount numeric(16,2) not null check (amount <> 0),
  days int not null default 0,
  cost_code text not null references cost_codes(code),
  funding_source text not null references funding_sources(id),
  status text not null default 'Pending approval' check (status in ('Pending approval','Needs board approval','Approved','Rejected')),
  board_action text,
  note text,
  submitted_by uuid references people(id),
  submitted_at timestamptz not null default now(),
  decided_by uuid references people(id),
  decided_at timestamptz,
  trace bigint references events(id),
  unique (cc, number)
);

-- Tex. Educ. Code 44.0411(d). Returns why a change order of p_amount would break the 25 percent rule, or null.
create or replace function co_cap_problem(p_cc text, p_amount numeric) returns text
language plpgsql stable security definer set search_path = public as $$
declare orig numeric; running numeric; after numeric := 0; crossed boolean := false; x record;
begin
  select original_amount into orig from construction_contracts where id = p_cc;
  if p_amount <= 0 then return null; end if;
  running := orig;
  if orig >= 1000000 then
    if (select coalesce(sum(amount), 0) from change_orders where cc = p_cc and status = 'Approved') + p_amount > orig * 0.25 then
      return format('Change orders on a contract of $1 million or more may not raise it more than 25%% (%s) over the original price (Tex. Educ. Code 44.0411(d)).', money_text(orig * 0.25));
    end if;
    return null;
  end if;
  for x in select amount from change_orders where cc = p_cc and status = 'Approved' order by decided_at, id loop
    if crossed then after := after + x.amount; else running := running + x.amount; if running >= 1000000 then crossed := true; end if; end if;
  end loop;
  if crossed and after + p_amount > orig * 0.25 then
    return format('This contract has reached $1 million through change orders, so later change orders may add at most 25%% of the original price (%s) (Tex. Educ. Code 44.0411(d)).', money_text(orig * 0.25));
  end if;
  return null;
end $$;

-- Money left in the project for this funding source (all lines): budget less commitments
create or replace function project_room(p_project text, p_fund text) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select sum(amount) from project_budget where project = p_project and funding_source = p_fund), 0)
       - coalesce((select sum(amount) from project_commitments where project = p_project and funding_source = p_fund), 0)
$$;

create or replace function submit_change_order(p_cc text, p_title text, p_reason text, p_amount numeric, p_days int default 0,
  p_cost_code text default null, p_description text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c construction_contracts; why text; st text := 'Pending approval'; nt text; cid text; ev bigint; room numeric;
begin
  if not capital_staff() then return refuse('capital.change_order.submit', 'Only Construction staff enter change orders.', p_title); end if;
  select * into c from construction_contracts where id = p_cc;
  if not found then raise exception 'No contract %', p_cc; end if;
  if c.status in ('Final accepted','Closed') then return jsonb_build_object('allowed', false, 'reason', 'The work has been accepted; the contract is closed to change orders.'); end if;
  if coalesce(p_amount, 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter the change in contract price (negative for a deduct).'); end if;
  why := co_cap_problem(p_cc, p_amount);
  if why is not null then return refuse('capital.change_order.submit', why, p_cc); end if;
  room := project_room(c.project, c.funding_source);
  if p_amount > room then
    st := 'Needs board approval';
    nt := format('Raises the Board-approved project budget by %s. Needs Board approval before the work (CV(LOCAL)).', money_text(p_amount - room));
  end if;
  insert into change_orders (cc, project, number, title, reason, description, amount, days, cost_code, funding_source, status, note, submitted_by)
    values (p_cc, c.project, (select coalesce(max(number), 0) + 1 from change_orders where cc = p_cc), p_title, p_reason, p_description, p_amount,
            coalesce(p_days, 0), coalesce(p_cost_code, c.cost_code), c.funding_source, st, nt, current_person_id())
    returning id into cid;
  ev := _publish('capital.change_order.submitted', jsonb_build_object('change_order', cid, 'project', c.project, 'amount', p_amount, 'status', st), null);
  update change_orders set trace = ev where id = cid;
  perform write_audit('capital.change_order.submit', 'Allowed', format('%s %s %s', cid, money_text(p_amount), st));
  return jsonb_build_object('allowed', true, 'id', cid, 'status', st, 'note', nt);
end $$;

-- Approve. A change order that raises the project budget needs the Board's action recorded first (p_board_action).
-- Money moves into the line from the project's contingency first, then other lines of the same funding source.
create or replace function approve_change_order(p_id text, p_board_action text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare co change_orders; c construction_contracts; a jsonb; why text; short numeric; need numeric; take numeric; src record;
        fund_left numeric; ev bigint; c1 bigint; c2 bigint;
begin
  select * into co from change_orders where id = p_id for update;
  if not found then raise exception 'No change order %', p_id; end if;
  if co.status not in ('Pending approval','Needs board approval') then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || co.status || '.'); end if;
  select * into c from construction_contracts where id = co.cc;
  -- No dollar limit here: CV(LOCAL) delegates change orders within the Board-approved project budget; the budget test below is the limit
  a := authorize('capital.change_order.approve', dept_for('capital'), null, array[co.submitted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := co_cap_problem(co.cc, co.amount);
  if why is not null then return refuse('capital.change_order.approve', why, p_id); end if;

  short := co.amount - project_room(co.project, co.funding_source);
  if short > 0 then
    if coalesce(trim(p_board_action), '') = '' then
      update change_orders set status = 'Needs board approval',
        note = format('Raises the Board-approved project budget by %s. Needs Board approval before the work (CV(LOCAL)).', money_text(short)) where id = p_id;
      return refuse('capital.change_order.approve', format('This raises the project budget by %s. Record the Board''s action to approve it (CV(LOCAL)).', money_text(short)), p_id);
    end if;
    select f.authorized - coalesce((select sum(amount) from project_budget b where b.funding_source = f.id), 0) into fund_left
      from funding_sources f where f.id = co.funding_source;
    if fund_left < short then
      return refuse('capital.change_order.approve', format('%s has only %s not yet budgeted to projects.', co.funding_source, money_text(fund_left)), p_id);
    end if;
    insert into project_budget (project, cost_code, funding_source, amount) values (co.project, co.cost_code, co.funding_source, short)
      on conflict (project, cost_code, funding_source) do update set amount = project_budget.amount + excluded.amount;
    insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, approved_by)
      values (co.project, co.cost_code, co.funding_source, short, 'Amendment', format('%s, Board action %s', p_id, p_board_action), current_person_id());
  end if;

  -- Cover the line from contingency, then other lines (a budget adjustment within the project, CV(LOCAL))
  need := co.amount - line_uncommitted(co.project, co.cost_code, co.funding_source);
  if need > 0 then
    for src in select b.cost_code, line_uncommitted(b.project, b.cost_code, b.funding_source) as free
               from project_budget b join cost_codes k on k.code = b.cost_code
               where b.project = co.project and b.funding_source = co.funding_source and b.cost_code <> co.cost_code
               order by (k.category = 'Contingency') desc, 2 desc loop
      exit when need <= 0;
      take := least(need, src.free);
      continue when take <= 0;
      update project_budget set amount = amount - take where project = co.project and cost_code = src.cost_code and funding_source = co.funding_source;
      insert into project_budget (project, cost_code, funding_source, amount) values (co.project, co.cost_code, co.funding_source, take)
        on conflict (project, cost_code, funding_source) do update set amount = project_budget.amount + excluded.amount;
      insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, approved_by)
        values (co.project, src.cost_code, co.funding_source, -take, 'Transfer', 'To cover ' || p_id, current_person_id()) returning id into c1;
      insert into budget_changes (project, cost_code, funding_source, delta, kind, reason, pair, approved_by)
        values (co.project, co.cost_code, co.funding_source, take, 'Transfer', 'To cover ' || p_id, c1, current_person_id()) returning id into c2;
      update budget_changes set pair = c2 where id = c1;
      need := need - take;
    end loop;
  end if;

  ev := _publish('capital.change_order.approved', jsonb_build_object('change_order', p_id, 'project', co.project, 'amount', co.amount), null);
  insert into project_commitments (project, cost_code, funding_source, amount, contract, note, created_by, trace)
    values (co.project, co.cost_code, co.funding_source, co.amount, c.contract, p_id || ': ' || co.title, current_person_id(), ev);
  insert into sov_lines (cc, line_no, description, cost_code, scheduled_value, change_order)
    values (co.cc, (select coalesce(max(line_no), 0) + 1 from sov_lines where cc = co.cc), p_id || ': ' || co.title, co.cost_code, co.amount, p_id);
  update change_orders set status = 'Approved', board_action = nullif(trim(p_board_action), ''), decided_by = current_person_id(), decided_at = now()
    where id = p_id;
  return a || jsonb_build_object('id', p_id, 'status', 'Approved', 'event', ev);
end $$;

create or replace function reject_change_order(p_id text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare co change_orders; a jsonb;
begin
  select * into co from change_orders where id = p_id for update;
  if not found then raise exception 'No change order %', p_id; end if;
  if co.status not in ('Pending approval','Needs board approval') then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || co.status || '.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the reason.'); end if;
  a := authorize('capital.change_order.approve', dept_for('capital'), null, array[co.submitted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update change_orders set status = 'Rejected', note = p_reason, decided_by = current_person_id(), decided_at = now() where id = p_id;
  return a;
end $$;

-- ===========================================================================
-- 4. Pay applications: contractor billing, certified, approved, then paid through Accounts Payable
-- ===========================================================================
create sequence pa_seq start 500;
create table pay_apps (
  id text primary key default 'PA-' || nextval('pa_seq'),
  cc text not null references construction_contracts(id),
  number int not null,
  kind text not null default 'Progress' check (kind in ('Progress','Retainage release')),
  period_to date not null,
  status text not null default 'Submitted' check (status in ('Submitted','Certified','Approved','Paid','Returned')),
  work_to_date numeric(16,2) not null default 0,
  stored_to_date numeric(16,2) not null default 0,
  retainage_pct numeric(5,2) not null default 0,
  retainage_to_date numeric(16,2) not null default 0,
  previous_due numeric(16,2) not null default 0,
  amount_due numeric(16,2) not null check (amount_due > 0),
  invoice text references invoices(id),
  due_on date,
  note text,
  submitted_by uuid references people(id), submitted_at timestamptz not null default now(),
  certified_by uuid references people(id), certified_at timestamptz,
  approved_by uuid references people(id), approved_at timestamptz,
  unique (cc, number)
);
create table pay_app_lines (
  pay_app text not null references pay_apps(id) on delete cascade,
  sov_line bigint not null references sov_lines(id),
  this_period numeric(16,2) not null default 0 check (this_period >= 0),
  stored_to_date numeric(16,2) not null default 0 check (stored_to_date >= 0),
  primary key (pay_app, sov_line)
);

-- Lines: [{"sov_line": 12, "this_period": 50000, "stored": 0}]. Entered by Construction staff from the contractor's application.
create or replace function submit_pay_app(p_cc text, p_period_to date, p_lines jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c construction_contracts; ln jsonb; s sov_lines; prior numeric; work numeric := 0; stored numeric := 0; ret numeric; prev numeric; due numeric;
        pid text; ev bigint;
begin
  if not capital_staff() then return refuse('capital.pay_app.submit', 'Only Construction staff enter pay applications.', p_cc); end if;
  select * into c from construction_contracts where id = p_cc;
  if not found then raise exception 'No contract %', p_cc; end if;
  if c.status in ('Final accepted','Closed') then return jsonb_build_object('allowed', false, 'reason', 'The work has been accepted; bill retainage with a retainage release.'); end if;
  if exists (select 1 from pay_apps where cc = p_cc and status in ('Submitted','Certified')) then
    return jsonb_build_object('allowed', false, 'reason', 'Finish the open pay application first.');
  end if;
  if not exists (select 1 from sov_lines where cc = p_cc) then
    return jsonb_build_object('allowed', false, 'reason', 'Set up the schedule of values first.');
  end if;
  -- Work to date across every line: earlier billing plus this period
  for s in select * from sov_lines where cc = p_cc loop
    if s.scheduled_value < 0 then      -- a deduct change order is credited in full on the next billing
      work := work + s.scheduled_value;
      continue;
    end if;
    select coalesce(sum(l.this_period), 0) into prior from pay_app_lines l join pay_apps p on p.id = l.pay_app
      where l.sov_line = s.id and p.status <> 'Returned';
    select x into ln from jsonb_array_elements(p_lines) x where (x ->> 'sov_line')::bigint = s.id;
    if prior + coalesce((ln ->> 'this_period')::numeric, 0) > s.scheduled_value then
      return jsonb_build_object('allowed', false, 'reason', format('Line %s (%s) would bill %s of %s.', s.line_no, s.description,
             money_text(prior + (ln ->> 'this_period')::numeric), money_text(s.scheduled_value)));
    end if;
    work := work + prior + coalesce((ln ->> 'this_period')::numeric, 0);
    stored := stored + coalesce((ln ->> 'stored')::numeric, 0);
  end loop;
  ret := round((work + stored) * c.retainage_pct / 100, 2);
  select coalesce(sum(amount_due), 0) into prev from pay_apps where cc = p_cc and kind = 'Progress' and status <> 'Returned';
  due := work + stored - ret - prev;
  if due <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing new to bill this period.'); end if;
  insert into pay_apps (cc, number, period_to, work_to_date, stored_to_date, retainage_pct, retainage_to_date, previous_due, amount_due, submitted_by)
    values (p_cc, (select coalesce(max(number), 0) + 1 from pay_apps where cc = p_cc), p_period_to, work, stored, c.retainage_pct, ret, prev, due, current_person_id())
    returning id into pid;
  insert into pay_app_lines (pay_app, sov_line, this_period, stored_to_date)
    select pid, (x ->> 'sov_line')::bigint, coalesce((x ->> 'this_period')::numeric, 0), coalesce((x ->> 'stored')::numeric, 0)
    from jsonb_array_elements(p_lines) x where coalesce((x ->> 'this_period')::numeric, 0) > 0 or coalesce((x ->> 'stored')::numeric, 0) > 0;
  ev := _publish('capital.pay_app.submitted', jsonb_build_object('pay_app', pid, 'cc', p_cc, 'amount', due), null);
  perform write_audit('capital.pay_app.submit', 'Allowed', format('%s %s due %s', pid, p_cc, money_text(due)));
  return jsonb_build_object('allowed', true, 'id', pid, 'work_to_date', work, 'retainage_to_date', ret, 'amount_due', due);
end $$;

create or replace function certify_pay_app(p_id text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p pay_apps; a jsonb;
begin
  select * into p from pay_apps where id = p_id for update;
  if not found then raise exception 'No pay application %', p_id; end if;
  if p.status <> 'Submitted' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || p.status || '.'); end if;
  a := authorize('capital.pay_app.certify', dept_for('capital'), null, array[p.submitted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update pay_apps set status = 'Certified', certified_by = current_person_id(), certified_at = now() where id = p_id;
  return a;
end $$;

create or replace function return_pay_app(p_id text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p pay_apps; a jsonb;
begin
  select * into p from pay_apps where id = p_id for update;
  if not found then raise exception 'No pay application %', p_id; end if;
  if p.status not in ('Submitted','Certified') then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || p.status || '.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Tell the contractor what to fix.'); end if;
  a := authorize('capital.pay_app.certify', dept_for('capital'), null, array[p.submitted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update pay_apps set status = 'Returned', note = p_reason where id = p_id;
  return a;
end $$;

-- Approval turns the pay application into an Accounts Payable invoice; AP approves and pays it like any other.
create or replace function _pay_app_invoice(p pay_apps, c construction_contracts, p_note text)
returns text language plpgsql security definer set search_path = public as $$
declare inv text; due date := p.submitted_at::date + setting_num('prompt_pay_days')::int;
begin
  insert into invoices (vendor, invoice_no, invoice_date, received, amount, category, account, status, pay_amount, note, entered_by)
    values (c.vendor, p.id, p.period_to, p.submitted_at::date, p.amount_due, 'Construction pay application',
            (select account from funding_sources where id = c.funding_source), 'Ready for approval', p.amount_due,
            format('%s for %s (%s). %s Pay by %s (Gov''t Code 2251.021).', p.id, c.id, c.project, p_note, to_char(due, 'Mon DD, YYYY')), current_person_id())
    returning id into inv;
  update pay_apps set invoice = inv, due_on = due where id = p.id;
  return inv;
end $$;

create or replace function approve_pay_app(p_id text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p pay_apps; c construction_contracts; a jsonb; inv text; ev bigint;
begin
  select * into p from pay_apps where id = p_id for update;
  if not found then raise exception 'No pay application %', p_id; end if;
  if p.status <> 'Certified' then return jsonb_build_object('allowed', false, 'reason', p_id || ' needs certification first.'); end if;
  select * into c from construction_contracts where id = p.cc;
  -- Paying an approved contract isn't a new purchase: no purchase threshold; AP's own approvals and second approvals still apply
  a := authorize('capital.pay_app.approve', dept_for('capital'), null, array[p.submitted_by, p.certified_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update pay_apps set status = 'Approved', approved_by = current_person_id(), approved_at = now() where id = p_id;
  inv := _pay_app_invoice(p, c, format('Work to date %s, retainage held %s.', money_text(p.work_to_date + p.stored_to_date), money_text(p.retainage_to_date)));
  ev := _publish('capital.pay_app.approved', jsonb_build_object('pay_app', p_id, 'invoice', inv, 'amount', p.amount_due), null);
  return a || jsonb_build_object('invoice', inv, 'event', ev);
end $$;

-- Retainage held on a contract: the latest progress billing's retainage less what has been released
create or replace function retainage_held(p_cc text) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select retainage_to_date from pay_apps where cc = p_cc and kind = 'Progress' and status <> 'Returned' order by number desc limit 1), 0)
       - coalesce((select sum(amount_due) from pay_apps where cc = p_cc and kind = 'Retainage release' and status <> 'Returned'), 0)
$$;

create or replace function mark_substantial_completion(p_cc text, p_date date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('capital.final_acceptance', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  update construction_contracts set status = 'Substantially complete', substantial_completion_on = p_date where id = p_cc and status = 'Active';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Only an active contract can be marked substantially complete.'); end if;
  perform _publish('capital.contract.substantially_complete', jsonb_build_object('cc', p_cc, 'date', p_date), null);
  return a;
end $$;

create or replace function accept_final(p_cc text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('capital.final_acceptance', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if exists (select 1 from pay_apps where cc = p_cc and status in ('Submitted','Certified')) then
    return jsonb_build_object('allowed', false, 'reason', 'Finish the open pay application first.');
  end if;
  update construction_contracts set status = 'Final accepted', accepted_on = current_date, accepted_by = current_person_id()
    where id = p_cc and status in ('Active','Substantially complete');
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That contract is already accepted.'); end if;
  perform _publish('capital.contract.accepted', jsonb_build_object('cc', p_cc), null);
  return a || jsonb_build_object('retainage_held', retainage_held(p_cc));
end $$;

-- Release retainage (all or part) at substantial or final completion. Becomes an AP invoice.
create or replace function release_retainage(p_cc text, p_amount numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c construction_contracts; a jsonb; held numeric := retainage_held(p_cc); p pay_apps; pid text; inv text;
begin
  select * into c from construction_contracts where id = p_cc;
  if not found then raise exception 'No contract %', p_cc; end if;
  a := authorize('capital.retainage.release', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status = 'Active' then return jsonb_build_object('allowed', false, 'reason', 'Release retainage at substantial completion or after final acceptance (Gov''t Code 2252.032).'); end if;
  if p_amount <= 0 or p_amount > held then return jsonb_build_object('allowed', false, 'reason', format('Retainage held is %s.', money_text(held))); end if;
  insert into pay_apps (cc, number, kind, period_to, status, amount_due, retainage_pct, submitted_by, approved_by, approved_at, note)
    values (p_cc, (select coalesce(max(number), 0) + 1 from pay_apps where cc = p_cc), 'Retainage release', current_date, 'Approved', p_amount, c.retainage_pct,
            current_person_id(), current_person_id(), now(), p_note)
    returning * into p;
  inv := _pay_app_invoice(p, c, 'Retainage release.');
  return a || jsonb_build_object('id', p.id, 'invoice', inv);
end $$;

-- When Finance pays: project spending posts by cost code (PO-based spending as before, plus pay applications)
create or replace function capital_on_payment_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; i record; total numeric; posted numeric;
begin
  select * into e from events where id = p_event;
  insert into project_actuals (project, cost_code, funding_source, amount, invoice, trace)
    select q.capital_project, q.cost_code, q.funding_source, iv.pay_amount, iv.id, p_event
    from invoices iv join purchase_orders p on p.id = iv.po join requisitions q on q.id = p.requisition
    where iv.run = e.payload ->> 'run' and q.capital_project is not null;
  for i in select iv.id as invoice, iv.pay_amount, p.id as pay_app, c.project, c.cost_code, c.funding_source
           from invoices iv join pay_apps p on p.invoice = iv.id join construction_contracts c on c.id = p.cc
           where iv.run = e.payload ->> 'run' loop
    select coalesce(sum(l.this_period + l.stored_to_date), 0) into total from pay_app_lines l where l.pay_app = i.pay_app;
    posted := 0;
    if total > 0 then
      insert into project_actuals (project, cost_code, funding_source, amount, invoice, trace)
        select i.project, s.cost_code, i.funding_source, round(i.pay_amount * sum(l.this_period + l.stored_to_date) / total, 2), i.invoice, p_event
        from pay_app_lines l join sov_lines s on s.id = l.sov_line where l.pay_app = i.pay_app group by s.cost_code;
      select coalesce(sum(amount), 0) into posted from project_actuals where invoice = i.invoice;
    end if;
    if i.pay_amount - posted <> 0 then
      insert into project_actuals (project, cost_code, funding_source, amount, invoice, trace)
        values (i.project, i.cost_code, i.funding_source, i.pay_amount - posted, i.invoice, p_event);
    end if;
    update pay_apps set status = 'Paid' where id = i.pay_app;
  end loop;
end $$;

-- ===========================================================================
-- 5. RFIs and submittals
-- ===========================================================================
create sequence rfi_seq start 100;
create table rfis (
  id text primary key default 'RFI-' || nextval('rfi_seq'),
  project text not null references capital_projects(id),
  cc text references construction_contracts(id),
  subject text not null,
  question text not null,
  answer text,
  status text not null default 'Open' check (status in ('Open','Answered','Closed')),
  ball_in_court text not null default 'Architect' check (ball_in_court in ('Architect','Contractor','District','Engineer')),
  due_on date,
  cost_impact boolean not null default false,
  schedule_impact boolean not null default false,
  created_by uuid references people(id), created_at timestamptz not null default now(),
  answered_by uuid references people(id), answered_at timestamptz
);
create sequence sub_seq start 100;
create table submittals (
  id text primary key default 'SUB-' || nextval('sub_seq'),
  project text not null references capital_projects(id),
  cc text references construction_contracts(id),
  spec_section text not null,
  title text not null,
  revision int not null default 0,
  status text not null default 'Submitted' check (status in ('Submitted','Approved','Approved as noted','Revise and resubmit','Rejected')),
  ball_in_court text not null default 'Architect' check (ball_in_court in ('Architect','Contractor','District','Engineer')),
  due_on date,
  note text,
  created_by uuid references people(id), created_at timestamptz not null default now(),
  reviewed_by uuid references people(id), reviewed_at timestamptz
);

create or replace function save_rfi(p_project text, p_subject text, p_question text, p_due_on date default null,
  p_ball text default 'Architect', p_cc text default null, p_cost boolean default false, p_schedule boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare rid text;
begin
  if not capital_staff() then return refuse('capital.rfi.save', 'Only Construction staff log RFIs.', p_subject); end if;
  if coalesce(trim(p_subject), '') = '' or coalesce(trim(p_question), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter the subject and the question.'); end if;
  insert into rfis (project, cc, subject, question, due_on, ball_in_court, cost_impact, schedule_impact, created_by)
    values (p_project, p_cc, p_subject, p_question, coalesce(p_due_on, current_date + 7), p_ball, p_cost, p_schedule, current_person_id()) returning id into rid;
  return jsonb_build_object('allowed', true, 'id', rid);
end $$;

create or replace function answer_rfi(p_id text, p_answer text, p_close boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.rfi.answer', 'Only Construction staff record RFI answers.', p_id); end if;
  update rfis set answer = coalesce(nullif(trim(p_answer), ''), answer), status = case when p_close then 'Closed' else 'Answered' end,
    ball_in_court = 'Contractor', answered_by = current_person_id(), answered_at = now() where id = p_id and status <> 'Closed';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That RFI is closed.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_submittal(p_project text, p_spec text, p_title text, p_due_on date default null, p_cc text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare sid text;
begin
  if not capital_staff() then return refuse('capital.submittal.save', 'Only Construction staff log submittals.', p_title); end if;
  insert into submittals (project, cc, spec_section, title, due_on, created_by)
    values (p_project, p_cc, p_spec, p_title, coalesce(p_due_on, current_date + 14), current_person_id()) returning id into sid;
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

create or replace function review_submittal(p_id text, p_status text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.submittal.review', 'Only Construction staff record submittal reviews.', p_id); end if;
  if p_status = 'Submitted' then   -- the contractor resubmits
    update submittals set status = 'Submitted', revision = revision + 1, ball_in_court = 'Architect', note = p_note, due_on = current_date + 14
      where id = p_id and status in ('Revise and resubmit','Rejected');
  else
    update submittals set status = p_status, note = p_note, reviewed_by = current_person_id(), reviewed_at = now(),
      ball_in_court = case when p_status in ('Revise and resubmit','Rejected') then 'Contractor' else 'District' end
      where id = p_id and status = 'Submitted';
  end if;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That submittal isn''t waiting for this step.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 6. Views for the screens and the monthly board report
-- ===========================================================================
create or replace view construction_contract_status with (security_invoker = true) as
select c.id, c.project, c.contract, k.key as contract_key, v.name as vendor, c.kind, c.status, c.original_amount, c.retainage_pct,
       c.cost_code, c.funding_source, c.substantial_completion_on, c.accepted_on, c.sbe_goal_pct,
       coalesce(co.approved, 0) as approved_changes, coalesce(co.pending, 0) as pending_changes, coalesce(co.pending_count, 0) as pending_count,
       c.original_amount + coalesce(co.approved, 0) as revised_amount,
       case when c.original_amount > 0 then round(coalesce(co.approved_up, 0) / c.original_amount * 100, 1) end as change_pct,
       coalesce(b.billed, 0) as billed_to_date,
       case when c.original_amount + coalesce(co.approved, 0) > 0 then round(coalesce(b.billed, 0) / (c.original_amount + coalesce(co.approved, 0)) * 100, 1) end as pct_complete,
       retainage_held(c.id) as retainage_held,
       coalesce((select sum(amount_due) from pay_apps p where p.cc = c.id and p.status = 'Paid'), 0) as paid_to_date
from construction_contracts c
join records k on k.id = c.contract join records v on v.id = c.vendor
left join (select cc, sum(amount) filter (where status = 'Approved') as approved, sum(amount) filter (where status = 'Approved' and amount > 0) as approved_up,
                  sum(amount) filter (where status in ('Pending approval','Needs board approval')) as pending,
                  count(*) filter (where status in ('Pending approval','Needs board approval')) as pending_count
           from change_orders group by cc) co on co.cc = c.id
left join lateral (select work_to_date + stored_to_date as billed from pay_apps p where p.cc = c.id and p.kind = 'Progress' and p.status <> 'Returned'
                   order by number desc limit 1) b on true;

-- What CV(LOCAL) says goes to the Board each month: change orders approved and project budget adjustments
create or replace view board_report_items with (security_invoker = true) as
select 'Change order'::text as item, date_trunc('month', co.decided_at)::date as month, co.decided_at::date as on_date, co.project, p.name as project_name,
       co.id as ref, co.title as description, co.amount, co.board_action, co.reason as detail
from change_orders co join capital_projects p on p.id = co.project where co.status = 'Approved'
union all
select case when b.kind = 'Amendment' then 'Budget increase (Board)' else 'Budget adjustment' end, date_trunc('month', b.created_at)::date, b.created_at::date,
       b.project, p.name, b.cost_code || ' ' || b.funding_source, b.reason, b.delta, null, b.kind
from budget_changes b join capital_projects p on p.id = b.project where b.kind in ('Transfer','Amendment');

-- ===========================================================================
-- 7. Public bond dashboard: totals only, no names, no sign-in; off unless the district turns it on
-- ===========================================================================
create or replace function public_bond_dashboard() returns jsonb
language sql stable security definer set search_path = public as $$
  select case when not coalesce((select (value #>> '{}')::boolean from settings where key = 'public_bond_dashboard'), false)
    then jsonb_build_object('enabled', false)
    else jsonb_build_object('enabled', true, 'as_of', now(),
      'district', (select value #>> '{}' from settings where key = 'district_name'),
      'programs', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'election_date', g.election_date)), '[]') from capital_programs g),
      'propositions', (select coalesce(jsonb_agg(jsonb_build_object('program', s.program, 'name', s.name, 'authorized', s.authorized, 'sold', s.sold,
                        'budgeted', s.budgeted, 'committed', s.committed, 'spent', s.spent) order by s.funding_source), '[]') from program_summary s),
      'projects', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'campus', l.name, 'phase', p.phase, 'delivery_method', p.delivery_method,
                    'budget', t.budget, 'committed', t.committed, 'spent', t.spent, 'substantial_completion', p.substantial_completion,
                    'change_orders', coalesce((select sum(amount) from change_orders co where co.project = p.id and co.status = 'Approved'), 0)) order by p.id), '[]')
                   from capital_projects p left join records l on l.id = p.location
                   left join lateral (select sum(budget) budget, sum(committed) committed, sum(spent) spent from project_cost_summary s where s.project = p.id) t on true))
    end
$$;

-- ===========================================================================
-- 8. Access
-- ===========================================================================
do $$ declare t text; begin
  foreach t in array array['construction_contracts','sov_lines','change_orders','pay_apps','pay_app_lines','rfis','submittals'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (current_level() between 1 and 5)', t || '_staff', t);
  end loop;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on construction_contracts, sov_lines, change_orders, pay_apps, pay_app_lines, rfis, submittals, construction_contract_status, board_report_items from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke all on construction_contracts, sov_lines, change_orders, pay_apps, pay_app_lines, rfis, submittals, construction_contract_status, board_report_items from authenticated';
    execute 'grant select on construction_contracts, sov_lines, change_orders, pay_apps, pay_app_lines, rfis, submittals, construction_contract_status, board_report_items to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant all on construction_contracts, sov_lines, change_orders, pay_apps, pay_app_lines, rfis, submittals, construction_contract_status, board_report_items to service_role';
    execute 'grant all on sequence cc_seq, co_seq, pa_seq, rfi_seq, sub_seq, sov_lines_id_seq to service_role';
  end if;
end $$;

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname = any(array['capital_staff','money_text','retainage_limit','register_construction_contract',
             'save_schedule_of_values','co_cap_problem','project_room','submit_change_order','approve_change_order','reject_change_order',
             'submit_pay_app','certify_pay_app','return_pay_app','_pay_app_invoice','approve_pay_app','retainage_held',
             'mark_substantial_completion','accept_final','release_retainage','capital_on_payment_released',
             'save_rfi','answer_rfi','save_submittal','review_submittal','public_bond_dashboard']) loop
    execute format('revoke execute on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke execute on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke execute on function %s from authenticated', f); end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
grant execute on function
  retainage_held(text), co_cap_problem(text, numeric), project_room(text, text), retainage_limit(text, numeric),   -- used by views and screens
  register_construction_contract(text, text, text, numeric, numeric, text, text, numeric), save_schedule_of_values(text, jsonb),
  submit_change_order(text, text, text, numeric, int, text, text), approve_change_order(text, text), reject_change_order(text, text),
  submit_pay_app(text, date, jsonb), certify_pay_app(text), return_pay_app(text, text), approve_pay_app(text),
  mark_substantial_completion(text, date), accept_final(text), release_retainage(text, numeric, text),
  save_rfi(text, text, text, date, text, text, boolean, boolean), answer_rfi(text, text, boolean),
  save_submittal(text, text, text, date, text), review_submittal(text, text, text), public_bond_dashboard()
to authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then execute 'grant execute on function public_bond_dashboard() to anon'; end if;
end $$;
