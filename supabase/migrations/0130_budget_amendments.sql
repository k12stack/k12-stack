-- 0130 BF-19: budget amendments.
--
-- Source: Tex. Educ. Code § 44.006, supplied 2026-12-02 (docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md).
-- Public funds may not be spent except as the adopted budget provides; the board may amend the budget or adopt a
-- supplementary emergency budget for necessary unforeseen expenses; amendments are prepared and filed by SBOE rules.
--
-- Not supplied: the SBOE rules, and the district's CE(LOCAL) (source V-04). So which changes need a board vote is
-- the district's to say, and this enforces none of it (principle 5):
--   * the setting amendment_needs_board is added empty. It only sets the default on the form.
--   * whoever prepares an amendment marks whether it needs a board action. One that does moves no budget until the
--     action is recorded.
--   * budget transfers (0086) are unchanged: a cross-function transfer still shows "Pause and confirm".
--
--   budget_amendments / _lines    an amendment: its kind, reason, whether it needs the board, the board action, and
--                                 each account's change (up or down)
--   prepare_budget_amendment      finance.budget.prepare (Manager)
--   record_budget_amendment       finance.budget.amend (Director), never by whoever prepared it: applies the changes
--                                 to budget_lines, seals any papers filed with it, and, when the year's budget was
--                                 adopted through BF-18, keeps a locked Amended version of the whole budget after it
--   withdraw_budget_amendment     before it is recorded
--   budget_amendment_effect(id)   what it does: expenditure change, revenue change, and what is left to come from
--                                 fund balance. A revenue-supported increase is one where the revenue change covers it.
--
-- Revenue and expenditure come from the account's object code (FASRG Version 20, A.4: 5xxx revenues, 6xxx
-- expenditures; fasrg_object_classes). An account with no object code counts as an expenditure, as the older
-- spending accounts are.

create sequence if not exists budget_amendment_seq start 1;
create table budget_amendments (
  id              text not null default 'BA-' || nextval('budget_amendment_seq'),
  fiscal_year     int not null,
  kind            text not null default 'Amendment' check (kind in ('Amendment', 'Supplementary emergency budget')),
  reason          text not null check (length(trim(reason)) > 0),
  needs_board     boolean not null,
  status          text not null default 'Prepared' check (status in ('Prepared', 'Recorded', 'Withdrawn')),
  board_action    text,
  board_action_on date,
  version         text,                      -- the Amended version kept after it, when the year was adopted in BF-18
  prepared_by     uuid references people(id),
  prepared_at     timestamptz not null default now(),
  recorded_by     uuid references people(id),
  recorded_at     timestamptz,
  note            text,
  check (status <> 'Recorded' or not needs_board or coalesce(trim(board_action), '') <> '')
);
select _org_table('budget_amendments');
select _legal_hold_guard_on('budget_amendments');
alter table budget_amendments add primary key (org_id, id);
create policy budget_amendments_staff on budget_amendments for select to authenticated using ((select finance_staff()));
grant usage on sequence budget_amendment_seq to k12_app;

create table budget_amendment_lines (
  amendment text not null,
  account   uuid not null references records(id),
  change    numeric(14,2) not null check (change <> 0)
);
select _org_table('budget_amendment_lines');
select _legal_hold_guard_on('budget_amendment_lines');
alter table budget_amendment_lines add primary key (org_id, amendment, account);
alter table budget_amendment_lines add foreign key (org_id, amendment) references budget_amendments (org_id, id);
create policy budget_amendment_lines_staff on budget_amendment_lines for select to authenticated using ((select finance_staff()));

insert into authority_rules (action, role_min, note, org_id)
select 'finance.budget.amend', 'Director', 'Budget office: record a budget amendment (Tex. Educ. Code § 44.006)', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.budget.amend');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'amendment_needs_board', 'null'::jsonb,
       'A district choice, from its CE(LOCAL) (not uploaded). Tex. Educ. Code § 44.006 lets the board amend the budget; it does not say which changes are amendments.',
       'Finance', 'Budget amendments need a board action',
       'Only the default on the amendment form. Whoever prepares an amendment marks whether it needs the board; nothing is enforced from this setting until the district''s policy is uploaded and attested.',
       'boolean', 'cfo'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'amendment_needs_board');

-- Revenue, expenditure or other, from the account's object code.
create or replace function account_class(p_account uuid)
returns text language sql stable security definer set search_path = public as $$
  select coalesce((select c.class from records r join fasrg_object_classes c on c.first_digit = left(r.data -> 'fasrg' ->> 'object', 1)
                    where r.id = p_account order by c.edition desc limit 1), 'expenditure')
$$;

create or replace function budget_amendment_effect(p_id text)
returns jsonb language sql stable security definer set search_path = public as $$
  with l as (select account_class(account) as c, change from budget_amendment_lines where amendment = p_id)
  select jsonb_build_object(
    'expenditure_change', coalesce(sum(change) filter (where c in ('expenditure', 'other_use')), 0),
    'revenue_change',     coalesce(sum(change) filter (where c in ('revenue', 'other_source')), 0),
    'from_fund_balance',  greatest(coalesce(sum(change) filter (where c in ('expenditure', 'other_use')), 0)
                                 - coalesce(sum(change) filter (where c in ('revenue', 'other_source')), 0), 0),
    'revenue_supported',  coalesce(sum(change) filter (where c in ('expenditure', 'other_use')), 0) > 0
                          and coalesce(sum(change) filter (where c in ('revenue', 'other_source')), 0)
                              >= coalesce(sum(change) filter (where c in ('expenditure', 'other_use')), 0),
    'lines', count(*))
  from l where finance_staff()
$$;
grant execute on function budget_amendment_effect(text) to authenticated;

-- p_lines: [{"account": "199-11-6399.00-101", "change": 2500}, {"account": "199-00-5749.00-999", "change": 2500}]
create or replace function prepare_budget_amendment(p_fiscal_year int, p_kind text, p_reason text, p_needs_board boolean, p_lines jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; bid text; x jsonb;
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'An amendment needs a reason. Say what changed since the budget was adopted.');
  end if;
  if p_needs_board is null then
    return jsonb_build_object('allowed', false, 'reason', 'Say whether this amendment needs a board action. The district''s CE(LOCAL) decides; finance knows it.');
  end if;
  if coalesce(p_kind, 'Amendment') not in ('Amendment', 'Supplementary emergency budget') then
    return jsonb_build_object('allowed', false, 'reason', 'The kind is an amendment or a supplementary emergency budget (Tex. Educ. Code § 44.006). Choose one.');
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'An amendment needs at least one line. Enter each account and how much it goes up or down.');
  end if;
  if not exists (select 1 from budget_lines where fiscal_year = p_fiscal_year) then
    return jsonb_build_object('allowed', false, 'reason', format('Fiscal year %s has no adopted budget to amend. Adopt it first.', p_fiscal_year));
  end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    if not exists (select 1 from records where kind = 'account_code' and key = x ->> 'account') then
      return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Check the account code and try again.', x ->> 'account'));
    end if;
    if coalesce((x ->> 'change')::numeric, 0) = 0 then
      return jsonb_build_object('allowed', false, 'reason', format('The change for %s is zero. Enter how much it goes up or down.', x ->> 'account'));
    end if;
  end loop;
  if not exists (select 1 from jsonb_array_elements(p_lines) j(e) group by j.e ->> 'account' having sum((j.e ->> 'change')::numeric) <> 0) then
    return jsonb_build_object('allowed', false, 'reason', 'Every account''s changes add up to zero. Enter the changes the budget actually needs.');
  end if;
  insert into budget_amendments (fiscal_year, kind, reason, needs_board, prepared_by)
    values (p_fiscal_year, coalesce(p_kind, 'Amendment'), trim(p_reason), p_needs_board, current_person_id()) returning id into bid;
  insert into budget_amendment_lines (amendment, account, change)
    select bid, r.id, sum((j.e ->> 'change')::numeric) from jsonb_array_elements(p_lines) j(e)
      join records r on r.kind = 'account_code' and r.key = j.e ->> 'account'
     group by r.id having sum((j.e ->> 'change')::numeric) <> 0;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s prepared for %s: %s', bid, p_fiscal_year, trim(p_reason)));
  return a || jsonb_build_object('id', bid, 'effect', budget_amendment_effect(bid));
end $$;

create or replace function record_budget_amendment(p_id text, p_board_action text default null, p_board_action_on date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare am budget_amendments; a jsonb; bad text; prev text; nv text; me uuid := current_person_id(); sealed int;
begin
  select * into am from budget_amendments where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no amendment %s. Check it on the Budget screen.', p_id)); end if;
  if am.status <> 'Prepared' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so it cannot be recorded again. Prepare a new amendment if more is needed.', p_id, lower(am.status)));
  end if;
  a := authorize('finance.budget.amend', dept_for('accounts_payable'), null, array[am.prepared_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if am.needs_board and (coalesce(trim(p_board_action), '') = '' or p_board_action_on is null) then
    return refuse('finance.budget.amend', format('%s needs a board action, so it moves no budget until the action is recorded. Enter the board action and its date.', p_id), p_id);
  end if;
  if p_board_action_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'The board action date is in the future. Record it after the board votes.');
  end if;
  -- A decrease cannot take a line below zero, nor below what is already encumbered and spent on it.
  select string_agg(format('%s (%s available)', r.key, to_char(budget_available(l.account, am.fiscal_year), 'FM$999,999,990.00')), ', ') into bad
    from budget_amendment_lines l join records r on r.id = l.account
   where l.change < 0 and account_class(l.account) in ('expenditure', 'other_use') and -l.change > budget_available(l.account, am.fiscal_year)
      or l.change < 0 and -l.change > coalesce((select b.amount from budget_lines b where b.account = l.account and b.fiscal_year = am.fiscal_year), 0);
  if bad is not null then
    return jsonb_build_object('allowed', false, 'reason', format('A decrease is more than the line has left: %s. Change the amendment to take less.', bad));
  end if;

  update budget_lines b set amount = b.amount + l.change
    from budget_amendment_lines l where l.amendment = am.id and l.account = b.account and b.fiscal_year = am.fiscal_year;
  insert into budget_lines (account, fiscal_year, amount)
    select l.account, am.fiscal_year, l.change from budget_amendment_lines l
     where l.amendment = am.id and not exists (select 1 from budget_lines b where b.account = l.account and b.fiscal_year = am.fiscal_year);

  -- When the year was adopted through BF-18, keep the whole budget as it now stands as a locked Amended version.
  select id into prev from budget_versions where fiscal_year = am.fiscal_year and kind in ('Adopted', 'Amended') order by created_at desc limit 1;
  if prev is not null then
    insert into budget_versions (fiscal_year, kind, built_from, source, created_by, note)
      values (am.fiscal_year, 'Amended', 'version', prev, me, format('After %s (%s).', am.id, coalesce(trim(p_board_action), 'no board action needed')))
      returning id into nv;
    insert into budget_version_lines (version, account, organization, amount)
      select nv, b.account, r.data -> 'fasrg' ->> 'org', b.amount from budget_lines b join records r on r.id = b.account where b.fiscal_year = am.fiscal_year;
    update budget_versions set status = 'Locked' where id = nv;
  end if;

  update budget_amendments set status = 'Recorded', board_action = nullif(trim(p_board_action), ''), board_action_on = p_board_action_on,
         recorded_by = me, recorded_at = now(), version = nv where id = am.id;
  sealed := _seal_papers('budget_amendment', am.id, 'recorded', me);
  perform _publish('finance.budget.amended', jsonb_build_object('amendment', am.id, 'fiscal_year', am.fiscal_year,
    'board_action', nullif(trim(p_board_action), ''), 'effect', budget_amendment_effect(am.id)), null);
  perform write_audit('finance.budget.amend', 'Allowed', format('%s recorded for %s%s', am.id, am.fiscal_year,
    case when coalesce(trim(p_board_action), '') <> '' then ' under ' || trim(p_board_action) else '' end));
  return a || jsonb_build_object('id', am.id, 'version', nv, 'papers_sealed', sealed, 'effect', budget_amendment_effect(am.id));
end $$;

create or replace function withdraw_budget_amendment(p_id text, p_note text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; am budget_amendments;
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into am from budget_amendments where id = p_id for update;
  if not found or am.status <> 'Prepared' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting to be recorded. Only a prepared amendment can be withdrawn.', p_id));
  end if;
  if coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A withdrawal needs a reason. Say why it is no longer needed.');
  end if;
  update budget_amendments set status = 'Withdrawn', note = trim(p_note) where id = p_id;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s withdrawn: %s', p_id, trim(p_note)));
  return a || jsonb_build_object('id', p_id, 'status', 'Withdrawn');
end $$;

select _hand_functions_to_app();
