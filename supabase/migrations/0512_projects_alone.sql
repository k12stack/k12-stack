-- 0512: Project Management by itself.
--
-- What stopped a district from starting with Project Management, alone or not:
--   - no screen and no sheet made a bond program or a funding source, and every project needs both;
--   - no screen and no sheet set up a contract or its schedule of values, so change orders and pay applications stayed empty;
-- and what stopped it alone:
--   - a contract could come only from Purchasing;
--   - an approved pay application made an invoice in a stack that is off, never became Paid, and spent stayed at $0.
--
-- Money rules do not change: the same approvers, the same second and third person, the same budget and retainage limits.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'projects alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- A program or project by its id or its name, as a sheet from another program gives it
create function _find_program(p text) returns text language plpgsql stable set search_path = public as $$
declare v text; n int;
begin
  if nullif(trim(p), '') is null then raise exception 'Give the program.'; end if;
  select count(*), min(id) into n, v from capital_programs where lower(trim(p)) in (lower(id), lower(name));
  if n = 0 then raise exception 'There is no program called "%". Add it on Funding, or load Bond programs first.', trim(p); end if;
  if n > 1 then raise exception 'More than one program is called "%". Use its id.', trim(p); end if;
  return v;
end $$;
create function _find_project(p text) returns text language plpgsql stable set search_path = public as $$
declare v text; n int;
begin
  if nullif(trim(p), '') is null then raise exception 'Give the project.'; end if;
  select id into v from capital_projects where lower(id) = lower(trim(p));
  if v is not null then return v; end if;
  select count(*), min(id) into n, v from capital_projects where lower(name) = lower(trim(p));
  if n = 0 then raise exception 'There is no project called "%". Use its number, such as CP-101, or its exact name.', trim(p); end if;
  if n > 1 then raise exception 'More than one project is called "%". Use its number.', trim(p); end if;
  return v;
end $$;
create function _find_fund(p text) returns text language plpgsql stable set search_path = public as $$
declare v text; n int;
begin
  if nullif(trim(p), '') is null then raise exception 'Give the funding source.'; end if;
  select count(*), min(id) into n, v from funding_sources where lower(trim(p)) in (lower(id), lower(name));
  if n = 0 then raise exception 'There is no funding source called "%". Add it on Funding, or load Funding sources first.', trim(p); end if;
  if n > 1 then raise exception 'More than one funding source is called "%". Use its id.', trim(p); end if;
  return v;
end $$;
create function _find_cost_code(p text) returns text language plpgsql stable set search_path = public as $$
declare v text;
begin
  select code into v from cost_codes where lower(trim(p)) in (lower(code), lower(name)) order by (lower(code) = lower(trim(p))) desc limit 1;
  if v is null then raise exception 'There is no cost code "%". Load Cost codes, or use one of: %.', coalesce(trim(p), ''), (select string_agg(code, ', ' order by code) from cost_codes); end if;
  return v;
end $$;

do $do$
begin
  -- Plain words where the database's own error came through
  perform pg_temp.swap('save_capital_program(text,text,text,text,date)', $x$  if coalesce(trim(p_board_action), '') = '' then$x$,
    $x$  if coalesce(trim(p_id), '') = '' or coalesce(trim(p_name), '') = '' then return refuse('capital.program.save', 'A program needs a short id and a name.', p_id); end if;
  p_kind := (select k from unnest(array['Bond', 'Capital fund', 'Grant program', 'Other']) k where lower(k) = lower(trim(p_kind)));
  if p_kind is null then return refuse('capital.program.save', 'Kind is Bond, Capital fund, Grant program or Other.', p_id); end if;
  if coalesce(trim(p_board_action), '') = '' then$x$);
  perform pg_temp.swap('save_funding_source(text,text,text,text,numeric,text,text)', $x$  select coalesce(sum(amount), 0) into budgeted from project_budget where funding_source = p_id;$x$,
    $x$  if coalesce(trim(p_id), '') = '' or coalesce(trim(p_name), '') = '' or coalesce(trim(p_purpose), '') = '' then return refuse('capital.funding.save', 'A funding source needs a short id, a name and its purpose.', p_id); end if;
  p_kind := (select k from unnest(array['Bond proposition', 'Grant', 'Fund balance', 'Other']) k where lower(k) = lower(trim(p_kind)));
  if p_kind is null then return refuse('capital.funding.save', 'Kind is Bond proposition, Grant, Fund balance or Other.', p_id); end if;
  if coalesce(p_authorized, -1) < 0 then return refuse('capital.funding.save', 'Give the amount authorized.', p_id); end if;
  if not exists (select 1 from capital_programs where id = p_program) then return refuse('capital.funding.save', 'Add the program first, then what pays for it.', p_id); end if;
  if exists (select 1 from funding_sources where id = p_id and program <> p_program) then return refuse('capital.funding.save', 'That id is already a funding source of another program.', p_id); end if;
  select coalesce(sum(amount), 0) into budgeted from project_budget where funding_source = p_id;$x$);
  perform pg_temp.swap('save_capital_project(text,text,text,text,uuid,date,date,text,text)', $x$  if p_id is null then$x$,
    $x$  if p_id is null and not exists (select 1 from capital_programs where id = p_program) then return refuse('capital.project.save', 'Add the program first, on Funding.', p_name); end if;
  if p_id is null then$x$);
end $do$;

-- ---------- cost codes ----------
create function save_cost_code(p_code text, p_name text, p_category text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; cat text;
begin
  a := authorize('capital.budget.set', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select c into cat from unnest(array['Soft costs', 'Construction', 'FF&E', 'Technology', 'Contingency', 'Other']) c where lower(c) = lower(trim(coalesce(p_category, 'Other')));
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_name), '') = '' then return refuse('capital.cost_code.save', 'A cost code needs its code and a name.', p_code); end if;
  if cat is null then return refuse('capital.cost_code.save', 'Category is Soft costs, Construction, FF&E, Technology, Contingency or Other.', p_code); end if;
  insert into cost_codes (code, name, category) values (trim(p_code), trim(p_name), cat) on conflict (org_id, code) do update set name = excluded.name, category = excluded.category;
  return a;
end $$;

-- ---------- a contract on a project ----------
-- With Purchasing on, the contract is Purchasing's record and must be there first. With it off there is no such department,
-- so the Construction Director, who already allocates board-approved contracts to projects, records it here: the vendor, the
-- dates and the board action behind it. When Purchasing is turned on later it finds the same vendor and contract.
create function set_up_contract(p_project text, p_contract_number text, p_vendor_name text, p_kind text, p_amount numeric, p_retainage_pct numeric, p_cost_code text, p_fund text,
  p_starts date default null, p_ends date default null, p_board_action text default null, p_method text default null, p_sbe_goal numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; res jsonb; k text := trim(coalesce(p_contract_number, '')); vid uuid; vkey text; cid uuid; pj text; m text; kd text; why text;
begin
  a := authorize('capital.commitment.save', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin
    if k = '' then raise exception 'Give the contract its number.'; end if;
    pj := _find_project(p_project); p_cost_code := _find_cost_code(p_cost_code); p_fund := _find_fund(p_fund);
    kd := (select x from unnest(array['Construction', 'Professional services']) x where lower(x) = lower(trim(coalesce(p_kind, 'Construction'))));
    if kd is null then raise exception 'Kind is Construction or Professional services.'; end if;
    if coalesce(p_amount, 0) <= 0 then raise exception 'Give the original amount of the contract.'; end if;
    if coalesce(p_retainage_pct, 0) < 0 then raise exception 'Retainage is zero or more.'; end if;
    if not _stack_on('procurement') then
      if coalesce(trim(p_vendor_name), '') = '' then raise exception 'Give the contractor.'; end if;
      if p_starts is null or p_ends is null or p_ends < p_starts then raise exception 'Give the day the contract starts and the day it ends.'; end if;
      if coalesce(trim(p_board_action), '') = '' then raise exception 'Give the board action that approved the contract.'; end if;
      m := coalesce(nullif(trim(p_method), ''), 'Competitive sealed proposals');
      select min(id::text)::uuid into vid from records where kind = 'vendor' and lower(trim(p_vendor_name)) in (lower(name), lower(key));
      if vid is null then
        vkey := 'V-' || upper(left(trim(both '-' from regexp_replace(trim(p_vendor_name), '[^A-Za-z0-9]+', '-', 'g')), 40));
        if record_maybe('vendor', vkey) is not null then vkey := vkey || '-' || upper(substr(md5(trim(p_vendor_name)), 1, 4)); end if;
        res := _ok(save_vendor(vkey, trim(p_vendor_name)));
        vid := (res ->> 'id')::uuid;
      end if;
      cid := record_maybe('contract', k);
      if cid is null then
        cid := (_ok(save_record('contract', k, trim(p_vendor_name) || ', ' || (select name from capital_projects where id = pj), jsonb_build_object('vendor', (select key from records where id = vid)))) ->> 'id')::uuid;
        insert into contract_terms (contract, vendor, what, method, nte, starts, ends, board_action)
          values (cid, vid, (select name from capital_projects where id = pj), m, p_amount, p_starts, p_ends, trim(p_board_action));
      elsif not exists (select 1 from construction_contracts where project = pj and contract = cid) then
        if (select vendor from contract_terms where contract = cid) is distinct from vid then raise exception 'Contract % is already on file with another contractor.', k; end if;
        update contract_terms set nte = nte + p_amount, ends = greatest(ends, p_ends) where contract = cid;   -- one contract, a second project
      end if;
    end if;
    if record_maybe('contract', k) is null then raise exception 'There is no contract %. Purchasing loads it first.', k; end if;
    res := register_construction_contract(pj, k, kd, p_amount, p_retainage_pct, p_cost_code, p_fund, p_sbe_goal);
    if not (res ->> 'allowed')::boolean then raise exception '%', res ->> 'reason'; end if;
  exception when raise_exception then why := sqlerrm;       -- nothing is half saved
  end;
  if why is not null then return refuse('capital.contract.register', why, k); end if;
  return res;
end $$;

-- ---------- schedule of values, a line at a time ----------
create function _load_sov_line(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare c construction_contracts; n int; k text := _cell(r, 'contract_number'); code text; line int := _cell(r, 'line_no')::int; val numeric := _cell(r, 'value')::numeric; total numeric;
begin
  perform _ok(authorize('capital.sov.save', dept_for('capital')));
  select count(*) into n from construction_contracts x where x.id = upper(k) or x.contract = record_maybe('contract', k);
  if n = 0 then raise exception 'There is no contract % on a project. Load Construction contracts first.', k; end if;
  if n > 1 then raise exception 'Contract % is on more than one project. Use its CC number instead.', k; end if;
  select * into c from construction_contracts x where x.id = upper(k) or x.contract = record_maybe('contract', k);
  if exists (select 1 from pay_apps where cc = c.id and status <> 'Returned') then raise exception 'Billing has started on %. Change its schedule of values with a change order.', k; end if;
  if line < 1 or val < 0 then raise exception 'Line numbers start at 1, and a value is zero or more.'; end if;
  code := case when _cell(r, 'cost_code') is null then c.cost_code else _find_cost_code(_cell(r, 'cost_code')) end;
  if exists (select 1 from sov_lines where cc = c.id and line_no = line and change_order is not null) then raise exception 'Line % came from a change order.', line; end if;
  insert into sov_lines (cc, line_no, description, cost_code, scheduled_value) values (c.id, line, _cell(r, 'description'), code, val)
    on conflict (cc, line_no) do update set description = excluded.description, cost_code = excluded.cost_code, scheduled_value = excluded.scheduled_value;
  select sum(scheduled_value) into total from sov_lines where cc = c.id and change_order is null;
  if total > c.original_amount then raise exception 'The lines so far add up to %, and contract % is %.', money_text(total), k, money_text(c.original_amount); end if;
  return format('%s line %s. %s', k, line, case when total = c.original_amount then 'The lines add up to the contract.' else money_text(c.original_amount - total) || ' left to list.' end);
end $$;

-- ---------- money that finance paid, while Business and Finance is off ----------
alter table project_actuals add column reference text, add column paid_on date, add column pay_app text references pay_apps(id) deferrable, add column entered_by uuid references people(id) deferrable;
grant select (reference, paid_on, pay_app, entered_by) on project_actuals to authenticated;
insert into authority_rules (org_id, action, role_min, note)
  select id, 'capital.payment.record', 'Manager', 'Construction: record what the finance office paid on a project, while Business and Finance is off here' from organizations;

create function record_project_spending(p_project text, p_cost_code text, p_fund text, p_amount numeric, p_paid_on date, p_reference text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pj text; cc text; fu text;
begin
  a := authorize('capital.payment.record', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _stack_on('finance') then return refuse('capital.payment.record', 'Business and Finance posts spending here by itself, as it pays.', p_project); end if;
  begin pj := _find_project(p_project); cc := _find_cost_code(p_cost_code); fu := _find_fund(p_fund);
  exception when raise_exception then return refuse('capital.payment.record', sqlerrm, p_project); end;
  if coalesce(p_amount, 0) = 0 or p_paid_on is null or p_paid_on > _access_today() or coalesce(trim(p_reference), '') = '' then
    return refuse('capital.payment.record', 'Give the amount, the day it was paid, and the finance office''s number for it.', pj); end if;
  if not exists (select 1 from project_budget where project = pj and cost_code = cc and funding_source = fu) then
    return refuse('capital.payment.record', format('%s has no budget for %s from %s. Set the budget first.', pj, cc, fu), pj); end if;
  if exists (select 1 from project_actuals where project = pj and cost_code = cc and funding_source = fu and amount = p_amount and reference = trim(p_reference)) then
    return a || jsonb_build_object('project', pj, 'already', true); end if;
  insert into project_actuals (project, cost_code, funding_source, amount, reference, paid_on, entered_by) values (pj, cc, fu, p_amount, trim(p_reference), p_paid_on, current_person_id());
  return a || jsonb_build_object('project', pj, 'already', false);
end $$;

-- Marks an approved pay application paid and spreads the money over its cost codes, as capital_on_payment_released does
create function record_pay_app_paid(p_id text, p_reference text, p_paid_on date default null, p_amount numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p pay_apps; c construction_contracts; d date := coalesce(p_paid_on, _access_today()); total numeric; posted numeric := 0;
begin
  select * into p from pay_apps where id = upper(trim(p_id)) for update;
  if not found then return refuse('capital.payment.record', format('There is no pay application %s.', p_id), p_id); end if;
  a := authorize('capital.payment.record', dept_for('capital'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _stack_on('finance') then return refuse('capital.payment.record', 'Business and Finance marks it paid by itself, when the payment is released.', p.id); end if;
  if p.status = 'Paid' then
    if exists (select 1 from project_actuals where pay_app = p.id and reference = trim(p_reference)) then return a || jsonb_build_object('id', p.id, 'already', true); end if;
    return refuse('capital.payment.record', p.id || ' is already marked paid.', p.id); end if;
  if p.status <> 'Approved' then return refuse('capital.payment.record', format('%s is %s. It is paid only after it is approved.', p.id, lower(p.status)), p.id); end if;
  if coalesce(trim(p_reference), '') = '' then return refuse('capital.payment.record', 'Give the check or payment number.', p.id); end if;
  if d > _access_today() then return refuse('capital.payment.record', 'The day it was paid is in the future.', p.id); end if;
  if p_amount is not null and p_amount <> p.amount_due then
    return refuse('capital.payment.record', format('%s is for %s and the payment is %s. Ask finance which is right before you record it.', p.id, money_text(p.amount_due), money_text(p_amount)), p.id); end if;
  select * into c from construction_contracts where id = p.cc;
  select coalesce(sum(this_period + stored_to_date), 0) into total from pay_app_lines where pay_app = p.id;
  if total > 0 then
    insert into project_actuals (project, cost_code, funding_source, amount, reference, paid_on, pay_app, entered_by)
      select c.project, s.cost_code, c.funding_source, round(p.amount_due * sum(l.this_period + l.stored_to_date) / total, 2), trim(p_reference), d, p.id, current_person_id()
        from pay_app_lines l join sov_lines s on s.id = l.sov_line where l.pay_app = p.id group by s.cost_code;
    select coalesce(sum(amount), 0) into posted from project_actuals where pay_app = p.id;
  end if;
  if p.amount_due <> posted then
    insert into project_actuals (project, cost_code, funding_source, amount, reference, paid_on, pay_app, entered_by) values (c.project, c.cost_code, c.funding_source, p.amount_due - posted, trim(p_reference), d, p.id, current_person_id());
  end if;
  update pay_apps set status = 'Paid' where id = p.id;
  perform _publish('capital.pay_app.paid', jsonb_build_object('pay_app', p.id, 'amount', p.amount_due), null);
  return a || jsonb_build_object('id', p.id, 'already', false);
end $$;

do $do$
begin
  -- No invoice in an Accounts Payable nobody here can open. The day it is due by is still kept
  perform pg_temp.swap('_pay_app_invoice(pay_apps,construction_contracts,text)', $x$begin
  insert into invoices$x$, $x$begin
  if not _stack_on('finance') then update pay_apps set due_on = due where id = p.id; return null; end if;
  insert into invoices$x$);
  -- A sheet can stop part way, so billing waits until the lines add up to the contract
  perform pg_temp.swap('_submit_pay_app(text,date,jsonb,uuid,uuid)', $x$  -- Work to date across every line: earlier billing plus this period$x$,
    $x$  if (select sum(scheduled_value) from sov_lines where cc = p_cc and change_order is null) is distinct from c.original_amount and not exists (select 1 from pay_apps where cc = p_cc and status <> 'Returned') then
    return jsonb_build_object('allowed', false, 'reason', format('The schedule of values adds up to %s and the contract is %s. Finish it first.',
      money_text((select coalesce(sum(scheduled_value), 0) from sov_lines where cc = p_cc and change_order is null)), money_text(c.original_amount)));
  end if;
  -- Work to date across every line: earlier billing plus this period$x$);

  perform pg_temp.swap('_import_row(text,jsonb)', $x$    perform _ok(save_capital_project(_cell(r,'program'), _cell(r,'name'), _cell(r,'location_key'), _cell(r,'delivery_method'), pid,$x$,
    $x$    perform _ok(save_capital_project(_find_program(_cell(r,'program')), _cell(r,'name'), _cell(r,'location_key'), _cell(r,'delivery_method'), pid,$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$set_project_budget(_cell(r,'project'), _cell(r,'cost_code'), _cell(r,'funding_source'),$x$,
    $x$set_project_budget(_find_project(_cell(r,'project')), _find_cost_code(_cell(r,'cost_code')), _find_fund(_cell(r,'funding_source')),$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'mfa_rules' then$x$, $x$  when 'capital_programs' then
    perform _ok(save_capital_program(_cell(r,'id'), _cell(r,'name'), coalesce(_cell(r,'kind'), 'Bond'), _cell(r,'board_action'), _cell(r,'election_date')::date));
    return 'Program ' || _cell(r,'name');
  when 'funding_sources' then
    perform _ok(save_funding_source(_cell(r,'id'), _find_program(_cell(r,'program')), _cell(r,'name'), coalesce(_cell(r,'kind'), 'Bond proposition'), _cell(r,'authorized')::numeric, _cell(r,'purpose'), _cell(r,'account_key')));
    return 'Funding source ' || _cell(r,'name');
  when 'bond_sales' then
    if exists (select 1 from bond_series where id = _cell(r,'series')) then return 'Series ' || _cell(r,'series') || ' is already on file'; end if;
    perform _ok(record_bond_sale(_cell(r,'series'), _find_fund(_cell(r,'funding_source')), _cell(r,'sale_date')::date, _cell(r,'par_amount')::numeric, _cell(r,'note')));
    return 'Bond sale ' || _cell(r,'series');
  when 'cost_codes' then
    perform _ok(save_cost_code(_cell(r,'code'), _cell(r,'name'), _cell(r,'category')));
    return 'Cost code ' || _cell(r,'code');
  when 'construction_contracts' then
    res := _ok(set_up_contract(_cell(r,'project'), _cell(r,'contract_number'), _cell(r,'vendor'), _cell(r,'kind'), _cell(r,'original_amount')::numeric, coalesce(_cell(r,'retainage_pct')::numeric, 0),
      _cell(r,'cost_code'), _cell(r,'funding_source'), _cell(r,'starts')::date, _cell(r,'ends')::date, _cell(r,'board_action'), _cell(r,'method'), _cell(r,'sbe_goal_pct')::numeric));
    return 'Contract ' || _cell(r,'contract_number') || ' is ' || (res ->> 'id');
  when 'schedule_of_values' then return _load_sov_line(r);
  when 'project_spending' then
    res := _ok(record_project_spending(_cell(r,'project'), _cell(r,'cost_code'), _cell(r,'funding_source'), _cell(r,'amount')::numeric, _cell(r,'paid_on')::date, _cell(r,'reference')));
    return 'Spending ' || _cell(r,'reference') || ' on ' || (res ->> 'project') || case when (res ->> 'already')::boolean then ' was already on file' else '' end;
  when 'pay_app_payments' then
    res := _ok(record_pay_app_paid(_cell(r,'pay_app'), _cell(r,'reference'), _cell(r,'paid_on')::date, _cell(r,'amount')::numeric));
    return (res ->> 'id') || case when (res ->> 'already')::boolean then ' was already marked paid' else ' is paid' end;
  when 'mfa_rules' then$x$);
end $do$;

-- The sheets, as scripts/import_spec.py has them: capital_programs funding_sources bond_sales cost_codes construction_contracts schedule_of_values project_spending pay_app_payments
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('capital_programs', 'Bond programs', 'Each bond or capital fund, with the board action behind it. Load this first, then Funding sources, then Capital projects.', 'Construction (Director)', '[{"name": "id", "required": true, "type": "text", "help": "A short id that never changes.", "example": "BOND26"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Bond 2026"}, {"name": "kind", "required": false, "type": "Bond | Capital fund | Grant program | Other", "help": "Blank means Bond.", "example": "Bond"}, {"name": "board_action", "required": true, "type": "text", "help": "The meeting and item that approved it.", "example": "Minutes 2026-02-12, item 8"}, {"name": "election_date", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-05-02"}]'::jsonb, 100),
  ('funding_sources', 'Funding sources', 'What pays for the projects in a program, such as each proposition and the amount voters approved.', 'Construction (Director)', '[{"name": "id", "required": true, "type": "text", "help": "A short id that never changes.", "example": "PROP-A"}, {"name": "program", "required": true, "type": "program id or name", "help": "", "example": "BOND26"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Proposition A, school buildings"}, {"name": "kind", "required": false, "type": "Bond proposition | Grant | Fund balance | Other", "help": "Blank means Bond proposition.", "example": "Bond proposition"}, {"name": "authorized", "required": true, "type": "money", "help": "The most that may be spent.", "example": "250000000"}, {"name": "purpose", "required": true, "type": "text", "help": "What the money may be used for.", "example": "New and renovated school buildings"}, {"name": "account_key", "required": false, "type": "account key", "help": "Only where Business and Finance is on.", "example": ""}]'::jsonb, 101),
  ('bond_sales', 'Bond sales', 'Bonds already sold, by series. A series on file is left alone.', 'Construction (Director) or the finance chief', '[{"name": "series", "required": true, "type": "text", "help": "", "example": "2026A"}, {"name": "funding_source", "required": true, "type": "funding source id or name", "help": "", "example": "PROP-A"}, {"name": "sale_date", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-08-20"}, {"name": "par_amount", "required": true, "type": "money", "help": "", "example": "80000000"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 102),
  ('cost_codes', 'Cost codes', 'The codes project budgets are kept by. A new district starts with a common set; add your own here.', 'Construction (Director)', '[{"name": "code", "required": true, "type": "text", "help": "", "example": "02-150"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Roofing"}, {"name": "category", "required": true, "type": "Soft costs | Construction | FF&E | Technology | Contingency | Other", "help": "", "example": "Construction"}]'::jsonb, 103),
  ('construction_contracts', 'Construction contracts', 'Each contract on a project, committed against its budget line. Load Capital projects and Project budgets first. Where Purchasing is on, it loads the contract first, and the contractor, dates and board action come from there.', 'Construction (Director)', '[{"name": "contract_number", "required": true, "type": "text", "help": "", "example": "26-014"}, {"name": "project", "required": true, "type": "project number or name", "help": "", "example": "CP-101"}, {"name": "vendor", "required": false, "type": "text", "help": "The contractor. Required where Purchasing is off.", "example": "Bayou Builders"}, {"name": "kind", "required": false, "type": "Construction | Professional services", "help": "Blank means Construction.", "example": "Construction"}, {"name": "original_amount", "required": true, "type": "money", "help": "Before any change order.", "example": "1850000"}, {"name": "retainage_pct", "required": false, "type": "number", "help": "Blank means none.", "example": "5"}, {"name": "cost_code", "required": true, "type": "cost code", "help": "", "example": "02-100"}, {"name": "funding_source", "required": true, "type": "funding source id or name", "help": "", "example": "PROP-A"}, {"name": "starts", "required": false, "type": "date YYYY-MM-DD", "help": "Required where Purchasing is off.", "example": "2026-09-01"}, {"name": "ends", "required": false, "type": "date YYYY-MM-DD", "help": "Required where Purchasing is off.", "example": "2027-08-31"}, {"name": "board_action", "required": false, "type": "text", "help": "Required where Purchasing is off.", "example": "Minutes 2026-08-13, item 11"}, {"name": "method", "required": false, "type": "text", "help": "How it was bought.", "example": "Competitive sealed proposals"}, {"name": "sbe_goal_pct", "required": false, "type": "number", "help": "", "example": ""}]'::jsonb, 104),
  ('schedule_of_values', 'Schedule of values', 'The lines a contractor bills against. The lines of a contract add up to its original amount before the first pay application. Closed once billing starts.', 'Construction (Manager and above)', '[{"name": "contract_number", "required": true, "type": "contract number", "help": "Or its CC number.", "example": "26-014"}, {"name": "line_no", "required": true, "type": "number", "help": "", "example": "1"}, {"name": "description", "required": true, "type": "text", "help": "", "example": "Mobilization"}, {"name": "value", "required": true, "type": "money", "help": "", "example": "92500"}, {"name": "cost_code", "required": false, "type": "cost code", "help": "Blank means the contract''s own.", "example": ""}]'::jsonb, 105),
  ('project_spending', 'Project spending from finance', 'What your finance program has paid on each project, by budget line. A line with the same reference and amount counts once. For a pay application, use Contractor payments instead.', 'Construction (Manager and above), where Business and Finance is off', '[{"name": "project", "required": true, "type": "project number or name", "help": "", "example": "CP-101"}, {"name": "cost_code", "required": true, "type": "cost code", "help": "", "example": "02-100"}, {"name": "funding_source", "required": true, "type": "funding source id or name", "help": "", "example": "PROP-A"}, {"name": "amount", "required": true, "type": "money", "help": "", "example": "14250.00"}, {"name": "paid_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-10-15"}, {"name": "reference", "required": true, "type": "text", "help": "Finance''s check, voucher or journal number.", "example": "CK-88120"}]'::jsonb, 106),
  ('pay_app_payments', 'Contractor payments', 'The pay applications your finance office has paid. Each is marked Paid here and its money counts as spent.', 'Construction (Manager and above), where Business and Finance is off', '[{"name": "pay_app", "required": true, "type": "pay application number", "help": "", "example": "PA-1001"}, {"name": "reference", "required": true, "type": "text", "help": "The check or payment number.", "example": "CK-88240"}, {"name": "paid_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means today.", "example": "2026-11-20"}, {"name": "amount", "required": false, "type": "money", "help": "Checked against the amount due.", "example": ""}]'::jsonb, 107)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('projects', 'capital_programs'), ('projects', 'funding_sources'), ('projects', 'bond_sales'), ('projects', 'cost_codes'), ('projects', 'construction_contracts'),
  ('projects', 'schedule_of_values'), ('projects', 'project_spending'), ('projects', 'pay_app_payments') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('construction_contracts', 'project_spending', 'pay_app_payments', 'cost_codes');

select _hand_functions_to_app();
