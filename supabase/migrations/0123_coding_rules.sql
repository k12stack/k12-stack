-- 0123 UX-01: buy without typing an account code.
--
-- A requester says what is being bought, where it is for, and what pays for it. The district's coding rules turn
-- that into the account code, and the review step shows the account and the rule that chose it, with its reason.
-- With no rule, the system does not guess: the requisition goes to Accounts Payable as "Needs coding", and whoever
-- codes it can make that choice the rule for next time.
--
--   coding_rules           per district: category, organization (a location, or any), funding (or any) -> account,
--                          with a note saying why. The most specific rule wins.
--   propose_account        the account, the rule and its note, or "no rule yet"
--   save_coding_rule       finance.coding.save, Specialist and above in Accounts Payable. The account must pass
--                          fasrg_check, so a proposed account always does.
--   submit_purchase_request  the requisition form's call: proposes, then runs the same three checks as
--                          submit_requisition; with no rule it is held for finance to code
--   code_requisition       Accounts Payable codes a held requisition, or corrects a proposed one before it is
--                          approved, and may make it the rule (finance.coding.save)
--
-- Import kind coding_rules. No law is cited: how a district codes its purchases is its own choice within the FASRG
-- account code structure, which fasrg_check enforces (SOURCES.fasrgCode).

create sequence if not exists coding_rule_seq start 1;

create table coding_rules (
  id           text not null default 'CR-' || nextval('coding_rule_seq'),
  category     text not null check (length(trim(category)) > 0),
  organization text,                 -- a location key; null means any
  funding      text,                 -- a funding source name; null means any
  account      uuid not null references records(id),
  note         text not null check (length(trim(note)) > 0),
  active       boolean not null default true,
  created_by   uuid references people(id),
  created_at   timestamptz not null default now()
);
select _org_table('coding_rules');
select _legal_hold_guard_on('coding_rules');
alter table coding_rules add primary key (org_id, id);
create unique index coding_rules_one on coding_rules (org_id, lower(category), coalesce(lower(organization), ''), coalesce(lower(funding), '')) where active;
create policy coding_rules_staff on coding_rules for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

alter table requisitions alter column account drop not null;
alter table requisitions drop constraint requisitions_status_check;
alter table requisitions add constraint requisitions_status_check check (status = any (array['Awaiting department approval', 'Needs coding', 'Pending approval',
  'PO issued', 'Returned', 'Denied', 'Stopped: over budget', 'Stopped: contract expired', 'Stopped: over contract limit', 'Held: procurement needed']));
-- A requisition has an account once it leaves Needs coding.
alter table requisitions add constraint requisitions_coded check (account is not null or status = 'Needs coding');
alter table requisitions add column if not exists buy_category text;
alter table requisitions add column if not exists buy_organization text;
alter table requisitions add column if not exists buy_funding text;
alter table requisitions add column if not exists coding_rule text;
alter table requisitions add column if not exists coded_by uuid references people(id);

insert into authority_rules (action, role_min, note, org_id)
select 'finance.coding.save', 'Specialist', 'Accounts Payable: save a coding rule, or code a requisition that has none', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.coding.save');

-- The most specific active rule for what is being bought.
create or replace function propose_account(p_category text, p_org text default null, p_funding text default null)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(
    (select jsonb_build_object('found', true, 'account', a.key, 'account_name', a.name, 'rule', c.id, 'note', c.note,
              'why', format('Rule %s: %s%s%s goes to %s. %s', c.id, c.category,
                            case when c.organization is null then '' else ' for ' || c.organization end,
                            case when c.funding is null then '' else ', paid from ' || c.funding end, a.key, c.note),
              'fasrg_ok', jsonb_array_length(coalesce(fasrg_check(a.data -> 'fasrg') -> 'refusals', '[]')) = 0)
       from coding_rules c join records a on a.id = c.account
      where c.active and lower(c.category) = lower(trim(p_category))
        and (c.organization is null or lower(c.organization) = lower(trim(p_org)))
        and (c.funding is null or lower(c.funding) = lower(trim(p_funding)))
      order by (c.organization is not null)::int + (c.funding is not null)::int desc, c.created_at desc
      limit 1),
    jsonb_build_object('found', false,
      'why', format('There is no coding rule yet for %s%s. Accounts Payable codes it, and can make that the rule for next time.',
                    coalesce(nullif(trim(p_category), ''), 'this purchase'), case when nullif(trim(p_org), '') is null then '' else ' for ' || trim(p_org) end)))
$$;

create or replace function save_coding_rule(p_category text, p_organization text, p_funding text, p_account_key text, p_note text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct records; bad jsonb; rid text;
begin
  a := authorize('finance.coding.save', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_category), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A rule needs a category. Say what kind of purchase it codes.');
  end if;
  if coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A rule needs a reason. Say why this kind of purchase goes to this account; requesters see it.');
  end if;
  select * into acct from records where kind = 'account_code' and key = p_account_key;
  if not found then
    return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Open it on Chart of accounts first.', p_account_key));
  end if;
  bad := fasrg_check(acct.data -> 'fasrg') -> 'refusals';
  if jsonb_array_length(coalesce(bad, '[]')) > 0 then
    return refuse('finance.coding.save', format('%s does not pass the state account code check: %s. Fix the account on Chart of accounts first.',
                  p_account_key, bad -> 0 ->> 'reason'), p_account_key);
  end if;
  update coding_rules set active = false
   where active and lower(category) = lower(trim(p_category)) and coalesce(lower(organization), '') = coalesce(lower(nullif(trim(p_organization), '')), '')
     and coalesce(lower(funding), '') = coalesce(lower(nullif(trim(p_funding), '')), '');
  insert into coding_rules (category, organization, funding, account, note, created_by)
    values (trim(p_category), nullif(trim(p_organization), ''), nullif(trim(p_funding), ''), acct.id, trim(p_note), current_person_id())
    returning id into rid;
  perform write_audit('finance.coding.save', 'Allowed', format('%s: %s / %s / %s -> %s', rid, p_category, coalesce(p_organization, 'any'), coalesce(p_funding, 'any'), p_account_key));
  return a || jsonb_build_object('id', rid, 'account', p_account_key);
end $$;

-- The requisition form's call. With a rule it is exactly submit_requisition; without one it waits for finance.
create or replace function submit_purchase_request(p_title text, p_department text, p_category text, p_organization text, p_funding text,
                                                   p_vendor_key text, p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p jsonb := propose_account(p_category, p_organization, p_funding); r jsonb; me uuid := current_person_id(); rid text; ev bigint;
begin
  if coalesce(p_amount, 0) <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The amount is zero or less. Enter what the purchase will cost.');
  end if;
  if (p ->> 'found')::boolean then
    r := submit_requisition(p_title, p_department, p ->> 'account', p_vendor_key, p_amount);
    if r ? 'id' then
      update requisitions set buy_category = trim(p_category), buy_organization = nullif(trim(p_organization), ''), buy_funding = nullif(trim(p_funding), ''),
             coding_rule = p ->> 'rule' where id = r ->> 'id';
    end if;
    return r || jsonb_build_object('account', p ->> 'account', 'rule', p ->> 'rule', 'why', p ->> 'why');
  end if;
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return refuse('procurement.requisition.submit', 'You need a department role to request a purchase. Ask whoever staffs your department to add you.', p_title);
  end if;
  insert into requisitions (title, department, account, vendor, amount, status, note, requested_by, buy_category, buy_organization, buy_funding)
    values (p_title, p_department, null, record_id('vendor', p_vendor_key), p_amount, 'Needs coding', p ->> 'why', me,
            trim(p_category), nullif(trim(p_organization), ''), nullif(trim(p_funding), ''))
    returning id into rid;
  ev := _publish('procurement.requisition.submitted', jsonb_build_object('requisition', rid, 'status', 'Needs coding', 'amount', p_amount), null);
  update requisitions set trace = ev where id = rid;
  perform write_audit('procurement.requisition.submit', 'Allowed', concat_ws('; ', rid, 'Needs coding', p ->> 'why'));
  return jsonb_build_object('allowed', true, 'id', rid, 'status', 'Needs coding', 'note', p ->> 'why', 'why', p ->> 'why');
end $$;

-- Accounts Payable codes a held requisition, or corrects a proposed account before approval, and the three checks
-- run on the account it now has. "Make this the rule" saves the choice for next time.
create or replace function code_requisition(p_req text, p_account_key text, p_make_rule boolean default false, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; q requisitions; acct uuid := record_id('account_code', p_account_key); c record; rule jsonb;
begin
  select * into q from requisitions where id = p_req;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no requisition %s. Check the number on the Requisitions screen.', p_req)); end if;
  a := authorize('finance.coding.save', dept_for('accounts_payable'), null, array[q.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if q.status not in ('Needs coding', 'Pending approval') then
    return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so its account can no longer be changed here. Ask Purchasing to cancel it and raise a new one.', p_req, q.status));
  end if;
  if acct is null then
    return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Open it on Chart of accounts first.', p_account_key));
  end if;
  if p_make_rule then
    if q.buy_category is null then
      return jsonb_build_object('allowed', false, 'reason', 'This requisition was entered with an account, not a category, so there is nothing to make a rule from. Save the rule on Settings instead.');
    end if;
    rule := save_coding_rule(q.buy_category, q.buy_organization, q.buy_funding, p_account_key, coalesce(nullif(trim(p_note), ''), format('Set by Accounts Payable when coding %s.', p_req)));
    if not (rule ->> 'allowed')::boolean then return rule; end if;
  end if;
  select * into c from requisition_checks(q.vendor, acct, q.amount);
  update requisitions set account = acct, status = c.status, contract = c.contract, note = c.note, coded_by = current_person_id(),
         coding_rule = coalesce(rule ->> 'id', coding_rule) where id = p_req;
  perform write_audit('finance.coding.save', 'Allowed', format('%s coded to %s: %s', p_req, p_account_key, c.status));
  return a || jsonb_build_object('id', p_req, 'status', c.status, 'note', c.note, 'rule', rule ->> 'id');
end $$;

-- Bulk load.
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''coding_rules''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'coding_rules' then
    perform _ok(save_coding_rule(_cell(r,'category'), _cell(r,'organization'), _cell(r,'funding'), _cell(r,'account'), _cell(r,'note')));
    return 'Coding rule for ' || _cell(r,'category') || ' -> ' || _cell(r,'account');
  when 'account_codes' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('coding_rules', 'Coding rules', 'How the district codes purchases, so requesters never type an account code: a category of purchase, optionally a location and a funding source, and the account it goes to, with the reason. The most specific rule wins. Every account must pass the state account code check.', 'Accounts Payable (Specialist and above)', '[{"name": "category", "required": true, "type": "text", "help": "What is being bought, as requesters will choose it.", "example": "Maintenance supplies"}, {"name": "organization", "required": false, "type": "text", "help": "A location key. Leave blank for any location.", "example": ""}, {"name": "funding", "required": false, "type": "text", "help": "A funding source. Leave blank for any.", "example": ""}, {"name": "account", "required": true, "type": "text", "help": "The account key it goes to.", "example": "199-51-6319.00-999"}, {"name": "note", "required": true, "type": "text", "help": "Why: requesters and approvers see it.", "example": "Parts and supplies the maintenance shops use"}]'::jsonb, 41)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
