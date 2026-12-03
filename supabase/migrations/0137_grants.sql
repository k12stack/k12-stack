-- 0137 BF-25: grants.
--
-- Source: V-12 (2 C.F.R. part 200 sections; the TEA grants handbook) is not supplied. The owner's PFIA specification
-- (PFIA-SPEC, a requirements map, not the regulation) asks for the award record, the rule set that governs each award,
-- and that the newest federal threshold is never applied to an award retroactively. So:
--   * the grant record holds the award, its period, its budget by object, its funding source, and the rule set the
--     district says governs it, in the district's own words;
--   * the allowability checklist is text the district enters;
--   * the period of availability is shown as dates, never enforced;
--   * a purchase on a federal grant's fund shows the federal threshold in force from BF-13's two-gated settings.
--
--   grants / grant_budget_lines   the award and its budget by object
--   grant_budget_to_actual(id)    budget against posted journal activity in the grant's fund, by object
--   grant_draws                   reimbursement requests and when the money came
--   grant_reimbursement(id)       the worksheet: spent to date, already requested, what to request now
--   purchase_thresholds_for(acct) for an account on a grant fund, the grant and the federal thresholds in force

create table grants (
  id             text not null check (id ~ '^[A-Z0-9-]{2,24}$'),
  name           text not null check (length(trim(name)) > 0),
  fund           text not null check (fund ~ '^[0-9]{3}$'),
  funding_source text not null check (funding_source in ('Federal', 'Federal through the state', 'State', 'Local', 'Private')),
  agency         text,
  listing_number text,                  -- the federal assistance listing, when there is one
  award_number   text,
  award_date     date,
  period_start   date not null,
  period_end     date not null check (period_end >= period_start),
  award_amount   numeric(16,2) not null check (award_amount > 0),
  indirect_rate  numeric(7,4) check (indirect_rate is null or (indirect_rate >= 0 and indirect_rate < 1)),
  rule_set       text,                  -- the rules the district says govern this award, as the award states them
  allowability   text,                  -- the district's own checklist
  status         text not null default 'Active' check (status in ('Active', 'Closed')),
  saved_by       uuid references people(id),
  saved_at       timestamptz not null default now()
);
select _org_table('grants');
select _legal_hold_guard_on('grants');
alter table grants add primary key (org_id, id);
create unique index grants_one_active_per_fund on grants (org_id, fund) where status = 'Active';
create policy grants_staff on grants for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create table grant_budget_lines (
  grant_id text not null,
  object   text not null check (object ~ '^6[0-9]{3}$'),
  amount   numeric(16,2) not null check (amount >= 0)
);
select _org_table('grant_budget_lines');
alter table grant_budget_lines add primary key (org_id, grant_id, object);
alter table grant_budget_lines add foreign key (org_id, grant_id) references grants (org_id, id);
create policy grant_budget_lines_staff on grant_budget_lines for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create sequence if not exists grant_draw_seq start 1;
create table grant_draws (
  id           text not null default 'GD-' || nextval('grant_draw_seq'),
  grant_id     text not null,
  through      date not null,
  amount       numeric(16,2) not null check (amount > 0),
  requested_by uuid references people(id),
  requested_at timestamptz not null default now(),
  received_on  date,
  receipt      text
);
select _org_table('grant_draws');
select _legal_hold_guard_on('grant_draws');
alter table grant_draws add primary key (org_id, id);
alter table grant_draws add foreign key (org_id, grant_id) references grants (org_id, id);
create policy grant_draws_staff on grant_draws for select to authenticated using ((select finance_staff()));
grant usage on sequence grant_draw_seq to k12_app;

insert into authority_rules (action, role_min, note, org_id)
select 'finance.grant.manage', 'Specialist', 'Accounts Payable: keep grant awards, budgets and reimbursement requests', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.grant.manage');

create or replace function save_grant(p_id text, p_name text, p_fund text, p_funding_source text, p_period_start date, p_period_end date, p_award_amount numeric,
  p_agency text default null, p_listing_number text default null, p_award_number text default null, p_award_date date default null,
  p_indirect_rate numeric default null, p_rule_set text default null, p_allowability text default null, p_budget jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; k text; v text; tot numeric := 0;
begin
  a := authorize('finance.grant.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(upper(trim(p_id)), '') !~ '^[A-Z0-9-]{2,24}$' or coalesce(trim(p_name), '') = '' or coalesce(p_fund, '') !~ '^[0-9]{3}$'
     or p_period_start is null or p_period_end is null or p_period_end < p_period_start or coalesce(p_award_amount, 0) <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A grant needs a code, a name, its three-digit fund, the period in order and the award amount. Fill in each one from the award.');
  end if;
  if p_funding_source not in ('Federal', 'Federal through the state', 'State', 'Local', 'Private') then
    return jsonb_build_object('allowed', false, 'reason', 'The funding source is not one of the choices. Choose federal, federal through the state, state, local or private.');
  end if;
  for k, v in select * from jsonb_each_text(coalesce(p_budget, '{}')) loop
    if k !~ '^6[0-9]{3}$' or v::numeric < 0 then
      return jsonb_build_object('allowed', false, 'reason', format('Budget line %s is not a 6xxx object with an amount of zero or more. Correct it.', k));
    end if;
    tot := tot + v::numeric;
  end loop;
  if tot > p_award_amount then
    return jsonb_build_object('allowed', false, 'reason', format('The budget lines add to $%s, more than the $%s award. Correct the budget.', to_char(tot, 'FM999,999,990.00'), to_char(p_award_amount, 'FM999,999,990.00')));
  end if;
  insert into grants (id, name, fund, funding_source, agency, listing_number, award_number, award_date, period_start, period_end, award_amount, indirect_rate, rule_set, allowability, saved_by)
    values (upper(trim(p_id)), trim(p_name), p_fund, p_funding_source, nullif(trim(p_agency), ''), nullif(trim(p_listing_number), ''), nullif(trim(p_award_number), ''), p_award_date,
            p_period_start, p_period_end, p_award_amount, p_indirect_rate, nullif(trim(p_rule_set), ''), nullif(trim(p_allowability), ''), current_person_id())
  on conflict (org_id, id) do update set name = excluded.name, fund = excluded.fund, funding_source = excluded.funding_source, agency = excluded.agency,
    listing_number = excluded.listing_number, award_number = excluded.award_number, award_date = excluded.award_date, period_start = excluded.period_start,
    period_end = excluded.period_end, award_amount = excluded.award_amount, indirect_rate = excluded.indirect_rate, rule_set = excluded.rule_set,
    allowability = excluded.allowability, saved_by = excluded.saved_by, saved_at = now();
  delete from grant_budget_lines where grant_id = upper(trim(p_id));
  insert into grant_budget_lines (grant_id, object, amount) select upper(trim(p_id)), k2, v2::numeric from jsonb_each_text(coalesce(p_budget, '{}')) as t(k2, v2);
  perform write_audit('finance.grant.manage', 'Allowed', format('Grant %s saved: fund %s, %s to %s, %s', upper(trim(p_id)), p_fund, p_period_start, p_period_end, p_award_amount));
  return a || jsonb_build_object('id', upper(trim(p_id)));
end $$;

-- Budget against posted journal activity in the grant's fund, by object, within the grant period.
create or replace function grant_budget_to_actual(p_grant text)
returns table (object text, budget numeric, actual numeric, remaining numeric)
language sql stable security definer set search_path = public as $$
  with g as (select * from grants where id = p_grant),
       act as (select r.data -> 'fasrg' ->> 'object' as object, sum(jl.debit - jl.credit) as actual
                 from journal_lines jl join journal_entries je on je.id = jl.entry join records r on r.id = jl.account, g
                where je.status = 'Posted' and jl.fund = g.fund and left(r.data -> 'fasrg' ->> 'object', 1) = '6'
                  and je.entry_date between g.period_start and g.period_end
                group by 1)
  select coalesce(b.object, act.object), coalesce(b.amount, 0), coalesce(act.actual, 0), coalesce(b.amount, 0) - coalesce(act.actual, 0)
    from (select object, amount from grant_budget_lines where grant_id = p_grant) b full join act on act.object = b.object
   where (select coalesce(current_level(), 0) between 1 and 5)
   order by 1
$$;
grant execute on function grant_budget_to_actual(text) to authenticated;

create or replace function grant_reimbursement(p_grant text, p_through date default current_date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare g grants; spent numeric; asked numeric; got numeric;
begin
  select * into g from grants where id = p_grant;
  if not found or not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'That grant is not one you can see. Ask finance.'); end if;
  select coalesce(sum(jl.debit - jl.credit), 0) into spent from journal_lines jl join journal_entries je on je.id = jl.entry join records r on r.id = jl.account
   where je.status = 'Posted' and jl.fund = g.fund and left(r.data -> 'fasrg' ->> 'object', 1) = '6' and je.entry_date between g.period_start and least(g.period_end, p_through);
  select coalesce(sum(amount), 0), coalesce(sum(amount) filter (where received_on is not null), 0) into asked, got from grant_draws where grant_id = p_grant;
  return jsonb_build_object('allowed', true, 'grant', g.id, 'through', p_through, 'spent', spent, 'requested', asked, 'received', got,
    'request_now', greatest(least(spent, g.award_amount) - asked, 0), 'award', g.award_amount, 'period_start', g.period_start, 'period_end', g.period_end,
    'outside_period', p_through > g.period_end, 'note', 'The period of availability is shown, not enforced. The award''s own terms decide what may be charged.');
end $$;
grant execute on function grant_reimbursement(text, date) to authenticated;

create or replace function request_grant_draw(p_grant text, p_through date, p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; w jsonb; did text;
begin
  a := authorize('finance.grant.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  w := grant_reimbursement(p_grant, p_through);
  if not (w ->> 'allowed')::boolean then return w; end if;
  if coalesce(p_amount, 0) <= 0 or p_amount > (w ->> 'request_now')::numeric then
    return jsonb_build_object('allowed', false, 'reason', format('The worksheet supports a request of up to $%s through %s. Request no more than that.',
      to_char((w ->> 'request_now')::numeric, 'FM999,999,990.00'), p_through));
  end if;
  insert into grant_draws (grant_id, through, amount, requested_by) values (p_grant, p_through, p_amount, current_person_id()) returning id into did;
  perform write_audit('finance.grant.manage', 'Allowed', format('%s requested on %s through %s: %s', did, p_grant, p_through, p_amount));
  return a || jsonb_build_object('id', did);
end $$;

create or replace function record_grant_draw_received(p_draw text, p_received_on date, p_receipt text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('finance.grant.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_received_on is null or p_received_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the day the money arrived. It cannot be in the future.');
  end if;
  update grant_draws set received_on = p_received_on, receipt = nullif(trim(p_receipt), '') where id = p_draw and received_on is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for money. It may be received already.', p_draw)); end if;
  return a || jsonb_build_object('id', p_draw);
end $$;

-- For a purchase: is its account on a federal grant's fund, and which federal thresholds are in force (BF-13)?
create or replace function purchase_thresholds_for(p_account uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare g grants; v_fund text;
begin
  select data -> 'fasrg' ->> 'fund' into v_fund from records where id = p_account;
  select * into g from grants where grants.fund = v_fund and grants.status = 'Active';
  if not found or g.funding_source not in ('Federal', 'Federal through the state') then
    return jsonb_build_object('grant', null, 'federal', false);
  end if;
  return jsonb_build_object('grant', g.id, 'grant_name', g.name, 'federal', true, 'rule_set', g.rule_set,
    'micro_purchase', federal_threshold('micro_purchase'), 'simplified_acquisition', federal_threshold('simplified_acquisition'),
    'note', 'The thresholds in force today. If the award''s own rule set fixes a different figure, the award governs; the system does not apply a newer figure to an older award on its own.');
end $$;
grant execute on function purchase_thresholds_for(uuid) to authenticated;

select _hand_functions_to_app();
