-- 0127 BF-16: budget versions and development.
--
-- Next year's budget is built in versions: Working while campuses and departments ask, Proposed when finance puts it
-- forward, Adopted when the board adopts it (BF-18), Amended after (BF-19). A version starts from this year's
-- adopted budget, from last year's actuals, or from zero. Campuses and departments see and ask for only their own
-- organization's lines, each with a justification; finance sees all of it and rolls it up.
--
-- Nothing that reads available budget changes: budget_lines stays the adopted budget, and a version reaches it only
-- through adoption (BF-18).
--
--   budget_organizations    per district: the FASRG organization code (the account's org segment) and the campus or
--                           department it belongs to. This is how "my organization" is known.
--   budget_versions         fiscal year, kind, status (Open or Locked), what it was built from
--   budget_version_lines    one amount per account, with the request's justification and who asked
--   my_budget_orgs()        the organization codes the signed-in person may ask for
--   start_budget(fy, from)  finance.budget.prepare: from 'adopted', 'actuals' or 'zero'
--   save_budget_request     a campus or department asks for an amount on one of its own lines, with a justification
--   budget_rollup(version)  totals by fund, function and organization, and in all
--
-- "Actuals" are BF-07's operating statement for the year before: revenue, expenditure and other sources and uses,
-- by account, for every fund. No law is cited: how a district builds its budget before adoption is its own process;
-- adoption (BF-18) is where the law sits.

create table budget_organizations (
  code       text not null check (code ~ '^[0-9]{3}$'),
  name       text not null,
  location   uuid references records(id),     -- a campus, through its location
  department text,                            -- or a department, by org unit id
  updated_by uuid references people(id),
  updated_at timestamptz not null default now()
);
select _org_table('budget_organizations');
alter table budget_organizations add primary key (org_id, code);
create policy budget_organizations_staff on budget_organizations for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create sequence if not exists budget_version_seq start 1;
create table budget_versions (
  id          text not null default 'BV-' || nextval('budget_version_seq'),
  fiscal_year int not null,
  kind        text not null check (kind in ('Working', 'Proposed', 'Adopted', 'Amended')),
  status      text not null default 'Open' check (status in ('Open', 'Locked')),
  built_from  text not null check (built_from in ('adopted', 'actuals', 'zero', 'version')),
  source      text,                            -- the version it was copied from, when built_from = 'version'
  note        text,
  created_by  uuid references people(id),
  created_at  timestamptz not null default now()
);
select _org_table('budget_versions');
select _legal_hold_guard_on('budget_versions');
alter table budget_versions add primary key (org_id, id);
create unique index budget_versions_one_working on budget_versions (org_id, fiscal_year) where kind = 'Working' and status = 'Open';
create policy budget_versions_staff on budget_versions for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create table budget_version_lines (
  version       text not null,
  account       uuid not null references records(id),
  organization  text,                          -- the account's FASRG org segment, kept for scoping
  amount        numeric(14,2) not null default 0,
  justification text,
  requested_by  uuid references people(id),
  requested_at  timestamptz
);
select _org_table('budget_version_lines');
alter table budget_version_lines add foreign key (org_id, version) references budget_versions (org_id, id);
select _legal_hold_guard_on('budget_version_lines');
alter table budget_version_lines add primary key (org_id, version, account);

insert into authority_rules (action, role_min, note, org_id)
select 'finance.budget.prepare', 'Manager', 'Accounts Payable: start a budget version and map organization codes to campuses and departments', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.budget.prepare');

-- The organizations a person may ask for: campuses they are assigned to or lead (campus_scope), and departments they
-- hold an active role in.
create or replace function my_budget_orgs(p_person uuid default null)
returns text[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct b.code), '{}') from budget_organizations b
   where b.location = any(campus_scope(coalesce(p_person, current_person_id())))
      or b.department in (select a.department_id from role_assignments a
                           where a.person_id = coalesce(p_person, current_person_id()) and assignment_active(a))
$$;

create policy budget_version_lines_scope on budget_version_lines for select to authenticated
  using ((select finance_staff()) or (select my_budget_orgs()) @> array[organization]);

create or replace function save_budget_organization(p_code text, p_name text, p_location_key text default null, p_department text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; loc uuid;
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_code, '') !~ '^[0-9]{3}$' then
    return jsonb_build_object('allowed', false, 'reason', 'An organization code is three digits, as in the account code. Enter it as the account shows it.');
  end if;
  if nullif(trim(p_location_key), '') is not null then
    loc := record_id('location', trim(p_location_key));
    if loc is null then return jsonb_build_object('allowed', false, 'reason', format('There is no location %s. Choose a campus from the list.', p_location_key)); end if;
  end if;
  insert into budget_organizations (code, name, location, department, updated_by)
    values (p_code, trim(p_name), loc, nullif(trim(p_department), ''), current_person_id())
  on conflict (org_id, code) do update set name = excluded.name, location = excluded.location, department = excluded.department,
    updated_by = excluded.updated_by, updated_at = now();
  perform write_audit('finance.budget.prepare', 'Allowed', format('Organization %s: %s', p_code, p_name));
  return a || jsonb_build_object('code', p_code);
end $$;

create or replace function start_budget(p_fiscal_year int, p_from text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; vid text; f text; n int;
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_from not in ('adopted', 'actuals', 'zero') then
    return jsonb_build_object('allowed', false, 'reason', 'A budget starts from the adopted budget, last year''s actuals, or zero. Choose one of those.');
  end if;
  if exists (select 1 from budget_versions where fiscal_year = p_fiscal_year and kind = 'Working' and status = 'Open') then
    return jsonb_build_object('allowed', false, 'reason', format('Fiscal year %s already has a working budget. Keep working in it, or lock it first.', p_fiscal_year));
  end if;
  insert into budget_versions (fiscal_year, kind, built_from, created_by, note)
    values (p_fiscal_year, 'Working', p_from, current_person_id(),
            case p_from when 'adopted' then format('Starts from the budget adopted for %s.', p_fiscal_year - 1)
                        when 'actuals' then format('Starts from what was actually received and spent in %s.', p_fiscal_year - 1)
                        else 'Starts from zero: every line is asked for.' end)
    returning id into vid;

  if p_from = 'adopted' then
    insert into budget_version_lines (version, account, organization, amount)
    select vid, b.account, r.data -> 'fasrg' ->> 'org', b.amount
      from budget_lines b join records r on r.id = b.account where b.fiscal_year = p_fiscal_year - 1;
  elsif p_from = 'actuals' then
    for f in select distinct l.fund from journal_lines l where l.fund is not null loop
      insert into budget_version_lines (version, account, organization, amount)
      select vid, r.id, r.data -> 'fasrg' ->> 'org', s.amount
        from fund_operating_statement(f, fiscal_year_start(p_fiscal_year - 1), (fiscal_year_start(p_fiscal_year) - 1)) s
        join records r on r.kind = 'account_code' and r.key = s.account_key
       where s.account_key is not null
      on conflict (org_id, version, account) do update set amount = budget_version_lines.amount + excluded.amount;
    end loop;
  else
    insert into budget_version_lines (version, account, organization, amount)
    select vid, b.account, r.data -> 'fasrg' ->> 'org', 0
      from budget_lines b join records r on r.id = b.account where b.fiscal_year = p_fiscal_year - 1;
  end if;
  get diagnostics n = row_count;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s: working budget for %s from %s', vid, p_fiscal_year, p_from));
  return a || jsonb_build_object('id', vid, 'lines', (select count(*) from budget_version_lines where version = vid));
end $$;

-- A campus or department asks for an amount on a line of its own organization. Finance may change any line.
create or replace function save_budget_request(p_version text, p_account_key text, p_amount numeric, p_justification text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v budget_versions; acct records; o text; me uuid := current_person_id();
begin
  select * into v from budget_versions where id = p_version;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no budget version %s. Check it on the Budget screen.', p_version)); end if;
  if v.status <> 'Open' or v.kind not in ('Working', 'Proposed') then
    return refuse('finance.budget.request', format('%s is %s and %s, so it takes no more requests. Ask finance which version is open.', p_version, lower(v.kind), lower(v.status)), p_version);
  end if;
  select * into acct from records where kind = 'account_code' and key = p_account_key;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Choose a line from your organization''s budget.', p_account_key)); end if;
  o := acct.data -> 'fasrg' ->> 'org';
  if me is null or not (finance_staff(me) or o = any(my_budget_orgs(me))) then
    return refuse('finance.budget.request', format('Account %s belongs to organization %s, which is not yours. Ask that campus or department, or finance.', p_account_key, coalesce(o, 'none')), p_account_key);
  end if;
  if p_amount is null or p_amount < 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The amount is missing or below zero. Enter what the line needs for the year.');
  end if;
  if coalesce(trim(p_justification), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A request needs a justification. Say what the money is for, so finance and the board can weigh it.');
  end if;
  insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at)
    values (p_version, acct.id, o, p_amount, trim(p_justification), me, now())
  on conflict (org_id, version, account) do update set amount = excluded.amount, justification = excluded.justification,
    requested_by = excluded.requested_by, requested_at = excluded.requested_at;
  perform write_audit('finance.budget.request', 'Allowed', format('%s %s: %s (%s)', p_version, p_account_key, p_amount, trim(p_justification)));
  return jsonb_build_object('allowed', true, 'version', p_version, 'account', p_account_key, 'amount', p_amount);
end $$;

-- Totals by fund, function and organization, and the whole. Runs as the caller, so a campus sees its own roll-up.
create or replace function budget_rollup(p_version text)
returns table (level text, key text, name text, amount numeric, lines int)
language sql stable set search_path = public as $$
  with l as (select bl.amount, r.data -> 'fasrg' as f from budget_version_lines bl join records r on r.id = bl.account where bl.version = p_version)
  select 'fund', f ->> 'fund', 'Fund ' || (f ->> 'fund'), sum(amount), count(*)::int from l group by f ->> 'fund'
  union all
  select 'function', f ->> 'function', 'Function ' || (f ->> 'function'), sum(amount), count(*)::int from l group by f ->> 'function'
  union all
  select 'organization', g.o, coalesce((select b.name from budget_organizations b where b.code = g.o), 'Organization ' || g.o), g.s, g.n
    from (select f ->> 'org' as o, sum(amount) as s, count(*)::int as n from l group by f ->> 'org') g
  union all
  select 'total', null, 'All lines', coalesce(sum(amount), 0), count(*)::int from l
  order by 1, 2
$$;
grant execute on function budget_rollup(text) to authenticated;

-- Bulk load the organization map.
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''budget_organizations''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'budget_organizations' then
    perform _ok(save_budget_organization(_cell(r,'code'), _cell(r,'name'), _cell(r,'location'), _cell(r,'department')));
    return 'Organization ' || _cell(r,'code') || ': ' || _cell(r,'name');
  when 'account_codes' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('budget_organizations', 'Budget organizations', 'Which campus or department each organization code in the account code belongs to, so a principal or department head sees and asks for only their own budget lines. One row per organization code.', 'Accounts Payable (Manager and above)', '[{"name": "code", "required": true, "type": "text", "help": "The three-digit organization code from the account code.", "example": "101"}, {"name": "name", "required": true, "type": "text", "help": "What people call it.", "example": "Riverbend Elementary"}, {"name": "location", "required": false, "type": "text", "help": "The campus''s location key, for a campus.", "example": "RBE"}, {"name": "department", "required": false, "type": "text", "help": "The department''s org unit id, for a department.", "example": "maintenance"}]'::jsonb, 42)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
