-- 0095. The CFO gate in core.
--
-- save_record() required a department role: `person_rank(me) < 1` denied, and a chief holds no department role by
-- design (authority model: a chief controls their own departments, and never holds a role inside one). So the two
-- finance functions a chief actually uses -- save_bank_account (0093/0094) and control_account (0091) -- wrote to
-- `records` directly after their own authorize() call, going around core's gate.
--
-- That was not only inelegant. The direct insert set no `created_by`, so a bank account the CFO recorded had no
-- creator at all, and the district-wide rule that whoever creates a record cannot pay it had nothing to read. It
-- also published no core.record.created event, so a new bank account never announced itself.
--
-- The fix is in core, where the hole was: a chief is recognised the same way approval_limit() already recognises
-- one, through chief_over(). Nothing else widens. The System Architect is still refused (level 6 is outside the
-- 1..5 range). The Superintendent is still refused -- they head an org unit of kind 'superintendent', not 'chief',
-- so chief_over() is false for them, which is right: the Superintendent reads records, they do not enter them.
--
-- Each stack's own authorize() call still decides who may do the specific thing. This gate is only about whether
-- a person may enter a record at all.

-- ---------------------------------------------------------------- 1. core: a chief may enter records

create or replace function save_record(p_kind text, p_key text, p_name text, p_data jsonb default '{}', p_owner_stack text default null, p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); existing records; ev bigint; rid uuid; action text; chief boolean;
begin
  action := 'core.record.save';
  chief := me is not null and chief_over(me);        -- a chief over any department: the same test approval_limit() uses
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or (person_rank(me) < 1 and not chief) then
    perform write_audit(action, 'Denied', format('%s %s: needs a department role', p_kind, p_key));
    return jsonb_build_object('allowed', false, 'reason', 'You need a department role to enter records.');
  end if;
  select * into existing from records where kind = p_kind and key = p_key;
  -- A chief outranks every department role, so the clerk rule does not hold them back.
  if found and existing.created_by is distinct from me and person_rank(me) < 2 and not chief then
    perform write_audit(action, 'Denied', format('%s %s: clerk editing another''s entry', p_kind, p_key));
    return jsonb_build_object('allowed', false, 'reason', 'Clerks can change only their own entries. Ask a Specialist to correct it.');
  end if;
  ev := _publish('core.record.' || case when found then 'updated' else 'created' end,
                 jsonb_build_object('kind', p_kind, 'key', p_key), p_caused_by);
  if found then
    update records set name = p_name, data = coalesce(p_data, '{}'), owner_stack = coalesce(p_owner_stack, owner_stack),
      trace = ev, updated_by = me, updated_at = now() where id = existing.id returning id into rid;
  else
    insert into records (kind, key, name, data, owner_stack, trace, created_by)
      values (p_kind, p_key, p_name, coalesce(p_data, '{}'), p_owner_stack, ev, me) returning id into rid;
  end if;
  perform write_audit(action, 'Allowed', format('%s %s', p_kind, p_key));
  return jsonb_build_object('allowed', true, 'id', rid, 'event', ev);
end $$;

-- ---------------------------------------------------------------- 2. finance: through the gate, not around it

-- Unchanged in what it checks and refuses. The record itself now goes through save_record(), so the bank account
-- carries its creator and announces itself like every other record. Everything after the record is bank-specific
-- and stays here.
create or replace function save_bank_account(p_key text, p_name text, p_bank text, p_purpose text,
  p_last4 text default null, p_cash_accounts text[] default null,
  p_depository_term_start date default null, p_depository_term_end date default null,
  p_selected_by text default null, p_board_action date default null,
  p_collateral_method text default null, p_surety_bond boolean default null,
  p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; saved jsonb; rec uuid; k text; acct uuid; bad text[] := '{}'; d jsonb;
begin
  a := authorize('finance.bank_account.save', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_bank), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A bank account needs a name and the bank it is at.');
  end if;
  if p_last4 is not null and p_last4 <> '' and p_last4 !~ '^[0-9]{4}$' then
    return refuse('finance.bank_account.save',
      'Enter the last four digits only. The full account and routing numbers are deliberately not stored anywhere in this system.', p_key);
  end if;

  d := jsonb_strip_nulls(jsonb_build_object(
         'bank', trim(p_bank), 'purpose', p_purpose, 'last4', nullif(p_last4, ''),
         'depository_term_start', p_depository_term_start, 'depository_term_end', p_depository_term_end,
         'selected_by', p_selected_by, 'board_action', p_board_action,
         'collateral_method', nullif(trim(p_collateral_method), ''), 'surety_bond', p_surety_bond));

  saved := save_record('bank_account', p_key, trim(p_name), d, 'finance', p_caused_by);
  if not (saved ->> 'allowed')::boolean then return saved; end if;
  rec := (saved ->> 'id')::uuid;

  if p_cash_accounts is not null then
    delete from bank_cash_accounts where bank_account = rec;
    foreach k in array p_cash_accounts loop
      acct := record_maybe('account_code', k);
      if acct is null then
        bad := bad || k;
      elsif (select fasrg_class(data -> 'fasrg') from records where id = acct) <> 'asset' then
        bad := bad || k;
      else
        insert into bank_cash_accounts (bank_account, account) values (rec, acct)
          on conflict (org_id, account) do update set bank_account = excluded.bank_account;
      end if;
    end loop;
  end if;

  perform write_audit('finance.bank_account.save', 'Allowed',
                      format('%s at %s%s', trim(p_name), trim(p_bank),
                             case when p_last4 is null or p_last4 = '' then '' else ' ending ' || p_last4 end));
  return jsonb_build_object('allowed', true, 'id', rec, 'key', p_key) || jsonb_build_object(
    'cash_accounts', (select count(*) from bank_cash_accounts where bank_account = rec),
    'accounts_not_cash', case when cardinality(bad) = 0 then null else bad end,
    'term_matches_fiscal_year',
      case when p_depository_term_start is null or p_depository_term_end is null then null
           else extract(month from p_depository_term_start) = setting_num('fiscal_year_start_month')
                and p_depository_term_end = (p_depository_term_start + interval '2 years - 1 day')::date end);
end $$;

-- control_account() keeps writing directly, and that is deliberate rather than the same oversight.
--
-- It runs inside automatic posting (_post_from_rules), which is driven by an event, not by a person. There may be
-- nobody signed in at all: an invoice approved this morning can post tonight. save_record() needs a person, and
-- correctly refuses without one, so routing this through it would make posting fail exactly when the district is
-- not watching -- the failure mode BF-03 was built to avoid. A control account is also not a district's choice to
-- make: FASRG fixes the object code (A.4.1, A.4.2), so there is no judgement here for a role to authorise.
--
-- What changes: when a person did cause the posting, they are recorded as the creator instead of the row being
-- left anonymous. When the system acted alone, created_by stays null, which is the honest answer. Either way the
-- audit line already says the account was opened and why.
create or replace function control_account(p_kind text, p_fund text) returns uuid
language plpgsql security definer set search_path = public as $$
declare obj text := control_object(p_kind); acct uuid; key text; nm text;
begin
  if p_fund is null or p_fund !~ '^[0-9]{3}$' then
    raise exception 'A % control account needs the fund it belongs to (got %)', p_kind, coalesce(p_fund, 'nothing');
  end if;
  select r.id into acct from records r
   where r.kind = 'account_code' and r.data -> 'fasrg' ->> 'fund' = p_fund
     and r.data -> 'fasrg' ->> 'object' = obj
   order by r.created_at limit 1;
  if acct is not null then return acct; end if;

  key := format('%s-%s', p_fund, obj);
  nm := format('%s-00-%s.00-999 %s', p_fund, obj,
               case p_kind when 'cash' then 'Cash and cash equivalents'
                           when 'ap' then 'Accounts payable'
                           when 'accrual' then 'Accrued expenditures' end);
  insert into records (kind, key, name, data, owner_stack, created_by)
    values ('account_code', key, nm,
            jsonb_build_object('fasrg', jsonb_build_object('fund', p_fund, 'function', '00', 'object', obj,
                                                           'sub', '00', 'org', '999', 'pic', '99'),
                               'control', p_kind),
            'finance', current_person_id())
    returning id into acct;
  perform write_audit('finance.journal.control_account', 'Allowed',
                      format('Opened %s for fund %s (object %s, %s)', key, p_fund, obj,
                             case p_kind when 'cash' then 'FASRG v20 A.4.1' else 'FASRG v20 A.4.2' end));
  return acct;
end $$;

select _hand_functions_to_app();
