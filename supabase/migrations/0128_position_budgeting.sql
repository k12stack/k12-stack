-- 0128 BF-17: position budgeting.
--
-- Salaries are most of a district's budget, so next year's budget needs the positions behind it: filled, vacant and
-- proposed, by account, with what each costs. Positions and pay belong to the Human Resource Stack. This stack never
-- reads its tables and keeps no copy of its records: it learns what it needs from the events Human Resource
-- announces, the way every stack hears from another (principle 1).
--
--   people.position.saved     new here. Human Resource announces a position whenever it is added or changes (title,
--                             FTE, account, status), from a trigger on its own table, so every path is covered:
--                             saving, hiring (Filled) and terminating (Vacant).
--   people.pay_rate.approved  already announced (0016). The approved annual cost of the position's rate.
--
--   position_budget           this stack's own budget facts per position, built only from those events, plus the
--                             positions finance proposes for next year (status Proposed), which Human Resource does
--                             not have yet
--   position_projection()     by account: positions filled, vacant and proposed, FTE, salaries, and benefits and
--                             retirement at the district's own rates
--
-- Benefit and retirement rates are settings the district enters, with its own basis: position_benefit_rate and
-- position_retirement_rate, both empty until the district sets them. This stack supplies no rate. Until a rate is
-- set, the projection shows salaries only and says the rate is not set.
--
-- With Human Resource turned off, no event arrives, position_budget holds only proposals, and the screen says
-- positions come from Human Resource.

-- ---------------------------------------------------------------- 1. Human Resource announces its positions

create or replace function _people_position_saved() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if tg_op = 'UPDATE' and (old.title, old.fte, old.account, old.status, old.campus, old.department_id)
                        is not distinct from (new.title, new.fte, new.account, new.status, new.campus, new.department_id) then
    return new;
  end if;
  perform _publish('people.position.saved', jsonb_build_object('position', new.code, 'title', new.title, 'fte', new.fte,
    'account', new.account, 'status', new.status, 'department', new.department_id, 'campus', new.campus), null);
  return new;
end $$;
drop trigger if exists positions_announce on positions;
create trigger positions_announce after insert or update on positions for each row execute function _people_position_saved();

-- ---------------------------------------------------------------- 2. this stack's budget facts per position

create table position_budget (
  position     text not null,                -- the position code Human Resource uses, or PROP-n for a proposal
  title        text not null,
  fte          numeric(4,2) not null default 1,
  account      uuid references records(id),
  status       text not null check (status in ('Filled', 'Vacant', 'Frozen', 'Closed', 'Proposed')),
  annual_rate  numeric(12,2),                -- from the last approved pay rate; or, for a vacancy or proposal, finance's estimate
  rate_source  text check (rate_source in ('approved pay rate', 'finance estimate')),
  rate_effective date,
  justification text,
  last_event   bigint references events(id),
  updated_at   timestamptz not null default now(),
  updated_by   uuid references people(id)
);
select _org_table('position_budget');
alter table position_budget add primary key (org_id, position);
create policy position_budget_finance on position_budget for select to authenticated using ((select finance_staff()));
create sequence if not exists position_proposal_seq start 1;

create or replace function finance_on_position_saved(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  insert into position_budget (org_id, position, title, fte, account, status, last_event)
    values (e.org_id, e.payload ->> 'position', e.payload ->> 'title', coalesce((e.payload ->> 'fte')::numeric, 1),
            nullif(e.payload ->> 'account', '')::uuid, e.payload ->> 'status', p_event)
  on conflict (org_id, position) do update set title = excluded.title, fte = excluded.fte, account = excluded.account,
    status = excluded.status, last_event = excluded.last_event, updated_at = now();
end $$;

create or replace function finance_on_pay_rate_approved(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events; amt numeric;
begin
  select * into e from events where id = p_event;
  if coalesce(e.payload ->> 'position', '') = '' then return; end if;
  amt := coalesce(nullif(e.payload ->> 'annual_rate', '')::numeric, nullif(e.payload ->> 'contract_amount', '')::numeric);
  if amt is null then return; end if;
  update position_budget set annual_rate = amt, rate_source = 'approved pay rate', rate_effective = nullif(e.payload ->> 'effective', '')::date,
         last_event = p_event, updated_at = now()
   where org_id = e.org_id and position = e.payload ->> 'position';
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'people.position.saved', 'Budget: the position, its FTE, account and status, for position budgeting', 'finance_on_position_saved')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;
update subscriptions set handler = 'finance_on_pay_rate_approved',
       purpose = 'Payroll: pay the approved check amount from the first check date; deductions stay with payroll. Budget: the position''s approved annual rate'
 where stack = 'finance' and pattern = 'people.pay_rate.approved' and handler is null;

-- ---------------------------------------------------------------- 3. the district's own rates

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, x.k, 'null'::jsonb, 'A district choice: the district enters its own rate and the source of it. This stack supplies no rate.',
       'Finance', x.l, x.d, 'number', 'cfo'
  from organizations o, (values
    ('position_benefit_rate', 'Benefits, as a percent of salary', 'Used to project the cost of benefits for each position in next year''s budget. Empty until the district sets it; the projection then shows salaries only.'),
    ('position_retirement_rate', 'Retirement, as a percent of salary', 'Used to project the district''s retirement cost for each position in next year''s budget. Empty until the district sets it; the projection then shows salaries only.')) x(k, l, d)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- ---------------------------------------------------------------- 4. proposals and estimates

insert into authority_rules (action, role_min, note, org_id)
select 'finance.position.budget', 'Manager', 'Accounts Payable: propose a position for next year, or estimate a vacancy''s cost', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.position.budget');

create or replace function save_position_proposal(p_title text, p_account_key text, p_fte numeric, p_annual_rate numeric, p_justification text, p_position text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid := record_id('account_code', p_account_key); pos text := nullif(trim(p_position), '');
begin
  a := authorize('finance.position.budget', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Choose the payroll line the position would be paid from.', p_account_key)); end if;
  if coalesce(p_fte, 0) <= 0 or p_fte > 1 then return jsonb_build_object('allowed', false, 'reason', 'FTE is more than 0 and at most 1. Enter the share of a full-time position.'); end if;
  if coalesce(p_annual_rate, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'The estimated annual cost is missing. Enter what the position would be paid for the year.'); end if;
  if coalesce(trim(p_justification), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A proposed position needs a justification. Say why the district needs it.'); end if;
  if pos is not null and exists (select 1 from position_budget where position = pos and status <> 'Proposed') then
    return jsonb_build_object('allowed', false, 'reason', format('%s is a Human Resource position, so it is changed there. Propose a new position here instead.', pos));
  end if;
  pos := coalesce(pos, 'PROP-' || nextval('position_proposal_seq'));
  insert into position_budget (position, title, fte, account, status, annual_rate, rate_source, justification, updated_by)
    values (pos, trim(p_title), p_fte, acct, 'Proposed', p_annual_rate, 'finance estimate', trim(p_justification), current_person_id())
  on conflict (org_id, position) do update set title = excluded.title, fte = excluded.fte, account = excluded.account,
    annual_rate = excluded.annual_rate, justification = excluded.justification, updated_by = excluded.updated_by, updated_at = now();
  perform write_audit('finance.position.budget', 'Allowed', format('%s proposed: %s, %s FTE, %s', pos, p_title, p_fte, p_annual_rate));
  return a || jsonb_build_object('position', pos);
end $$;

-- A vacancy has no current pay rate; finance estimates it. An approved pay rate later replaces the estimate.
create or replace function estimate_position_cost(p_position text, p_annual_rate numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p position_budget;
begin
  a := authorize('finance.position.budget', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from position_budget where position = p_position;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no position %s here. Positions arrive from Human Resource.', p_position)); end if;
  if p.rate_source = 'approved pay rate' then
    return jsonb_build_object('allowed', false, 'reason', format('%s has an approved pay rate, so it is not estimated. Change the rate in Human Resource.', p_position));
  end if;
  if coalesce(p_annual_rate, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'The estimate is missing. Enter what the position would cost for the year.'); end if;
  update position_budget set annual_rate = p_annual_rate, rate_source = 'finance estimate', updated_by = current_person_id(), updated_at = now() where position = p_position;
  return a || jsonb_build_object('position', p_position);
end $$;

-- ---------------------------------------------------------------- 5. the projection

create or replace function position_projection()
returns table (account uuid, account_key text, account_name text, filled int, vacant int, proposed int, fte numeric,
               salaries numeric, benefits numeric, retirement numeric, total numeric, unpriced int, note text)
language sql stable security definer set search_path = public as $$
  with r as (select setting_num('position_benefit_rate') as ben, setting_num('position_retirement_rate') as ret),
       p as (select * from position_budget where status in ('Filled', 'Vacant', 'Proposed') and finance_staff())
  select a.id, a.key, a.name,
         count(*) filter (where p.status = 'Filled')::int, count(*) filter (where p.status = 'Vacant')::int, count(*) filter (where p.status = 'Proposed')::int,
         sum(p.fte), coalesce(sum(p.annual_rate), 0),
         case when r.ben is null then null else round(coalesce(sum(p.annual_rate), 0) * r.ben / 100, 2) end,
         case when r.ret is null then null else round(coalesce(sum(p.annual_rate), 0) * r.ret / 100, 2) end,
         coalesce(sum(p.annual_rate), 0) + coalesce(round(coalesce(sum(p.annual_rate), 0) * r.ben / 100, 2), 0) + coalesce(round(coalesce(sum(p.annual_rate), 0) * r.ret / 100, 2), 0),
         count(*) filter (where p.annual_rate is null)::int,
         concat_ws(' ', case when r.ben is null or r.ret is null then 'The district''s benefit or retirement rate is not set, so they are left out.' end,
                        case when count(*) filter (where p.annual_rate is null) > 0 then format('%s position(s) have no rate yet.', count(*) filter (where p.annual_rate is null)) end)
    from p cross join r left join records a on a.id = p.account
   group by a.id, a.key, a.name, r.ben, r.ret
   order by a.key nulls last
$$;
grant execute on function position_projection() to authenticated;

select _hand_functions_to_app();
