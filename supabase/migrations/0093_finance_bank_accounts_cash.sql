-- BF-05 Bank accounts and cash (Business and Finance work order, rev. 2). MONEY.
--
-- BF-02 gave every fund a cash account, so the ledger knows how much cash each fund holds. It does not know
-- which bank that cash is actually in, and a district needs both: a fund statement is by fund, a bank
-- reconciliation is by bank account, and the two are not the same shape.
--
-- THE MODELLING PROBLEM, because it is the one thing here worth reading. BF-02 opens one cash account per fund
-- (199-1110, 616-1110, ...). A district does not keep one bank account per fund: it pools cash, so one
-- operating account at one bank holds the general fund, food service, most special revenue funds and so on,
-- while a bond account holds the capital projects funds. The relationship is many funds to one bank account.
-- So a bank account NAMES THE CASH ACCOUNTS IT HOLDS (bank_cash_accounts), and cash can then be shown both ways
-- from the same journal lines: by fund for reporting, by bank account for reconciliation. Nothing is copied --
-- the amounts always come from journal_lines, never from a balance kept on the bank account.
--
-- SECURITY. The full account number and routing number are NOT STORED ANYWHERE, not even encrypted. The work
-- order allows either; not storing them is the stronger choice and nothing in phase A needs them. Only the last
-- four digits are kept, which is what a person needs to tell two accounts apart. BF-10 is where bank files
-- define a real need, and it can add server-side encrypted storage then, as its own reviewed decision. The
-- record refuses anything longer than four digits in that field, so a full number cannot be typed in by
-- accident or habit.
--
-- ============================ WHAT WAS VERIFIED (V-06) ============================
-- The work order had V-06 -- depository contract and collateral rules -- as a PAUSE with "if unverified, leave
-- them out". Most of it is verifiable, so most of it is here. Read 2026-11-30:
--   * School district depositories are Tex. Educ. Code ch. 45, subch. G, §§ 45.201-45.209, and § 45.202
--     provides that a district's depository may be selected ONLY as that subchapter provides.
--     Source: TEA, "Summary of Laws and Procedures Pertaining to Depository Contracts for Independent School
--     Districts"; TEA, "Depository Contracts for School Districts".
--   * § 45.205: the depository contract term, and any extension, must coincide with the district's fiscal year.
--   * The contract runs a TWO-YEAR term and is renewed every two years.
--     Source: 19 Tex. Admin. Code § 109.52(b) figure, "Depository Contract for Funds of Independent School
--     Districts"; TEA, "Depository Contracts for School Districts".
--   * § 45.206: in selecting a depository a district must use a uniform bid or proposal blank in the form
--     prescribed by State Board of Education rule, which is 19 Tex. Admin. Code § 109.51. A district may add
--     other terms that do not unfairly restrict competition between banks (§ 45.206(b)).
--   * § 45.208 provides for the depository contract and the bond. The bond covers the district's deposits during
--     the term of the contract, less any applicable Federal Deposit Insurance Corporation insurance.
--   * § 45.208(e) was amended by S.B. 1376: as of June 4, 2019 a district is NOT required to submit its
--     Depository Contract for Funds of Independent School Districts, or its Texas Surety Bond form if
--     applicable, to TEA. All remaining depository contract rules stay in effect.
--     Source: TEA, "Summary of Laws and Procedures..." (the § 45.208(e) note).
--   * Collateral for public funds is Tex. Gov't Code ch. 2257, and the depository contract carries an
--     "Election of Collateral Method". Source: TEA, "Depository Contracts for School Districts" (related
--     statutes); TEA depository contract form, "Election of Collateral Method for Funds of Independent School
--     Districts".
--
-- ============================ WHAT IS STILL NOT VERIFIED ============================
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED: the collateral methods a district may elect, as an enumerated list.
--     The election exists and Gov't Code ch. 2257 governs it, but the methods themselves were not read, so the
--     field is free text carrying its citation, NOT a dropdown. Do not invent the options.
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED: what, if anything, a district files with TEA today. The sources
--     conflict by date -- the 19 TAC § 109.52(b) contract form (last modified 2014) says the district must
--     electronically file the contract, while the § 45.208(e) amendment effective June 4, 2019 removed the
--     requirement to submit it. The 2019 statute is later, but the current form was not read, so the screen
--     says "Pause and confirm" and the system neither asks for a filing date nor claims one is needed.
--   * Nothing here enforces a depository rule. The fields record what the district did and cite the law behind
--     each one; no date is computed from them and no contract is approved or refused by this migration.

-- ---------------------------------------------------------------- 1. a bank account is a shared record

alter table records drop constraint if exists records_kind_check;
alter table records add constraint records_kind_check
  check (kind in ('vendor', 'item', 'contract', 'account_code', 'asset', 'location', 'device', 'bank_account'));

-- Which cash accounts each bank account holds. Many funds to one bank account: that is what pooled cash is.
create table bank_cash_accounts (
  bank_account uuid not null references records(id) on delete cascade,
  account      uuid not null references records(id),
  primary key (bank_account, account)
);
select _org_table('bank_cash_accounts');
alter table bank_cash_accounts drop constraint bank_cash_accounts_pkey;
alter table bank_cash_accounts add constraint bank_cash_accounts_pkey primary key (org_id, bank_account, account);
create index bank_cash_accounts_account on bank_cash_accounts (account);

create policy bank_cash_accounts_staff on bank_cash_accounts for select to authenticated using ((select finance_staff()));
grant select on bank_cash_accounts to authenticated;

-- A cash account belongs to one bank account at a time: money is in one bank, not two.
create unique index bank_cash_accounts_one_bank on bank_cash_accounts (org_id, account);

-- ---------------------------------------------------------------- 2. what a bank account may say about itself

-- Checked on the way in, so a full account number cannot be stored by accident and a depository field cannot
-- carry a value the law does not recognise.
create or replace function _bank_account_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare d jsonb := coalesce(new.data, '{}'::jsonb); last4 text := d ->> 'last4';
begin
  if new.kind <> 'bank_account' then return new; end if;
  if current_setting('k12.cloning', true) = 'on' then return new; end if;

  -- The one rule that is about safety rather than tidiness.
  if last4 is not null and last4 <> '' and last4 !~ '^[0-9]{4}$' then
    raise exception 'A bank account record keeps the last four digits only, and nothing longer. The full account and routing numbers are deliberately not stored anywhere in this system.'
      using errcode = 'check_violation';
  end if;
  if d ? 'account_number' or d ? 'routing_number' or d ? 'account_no' or d ? 'routing' then
    raise exception 'The full account and routing numbers are deliberately not stored anywhere in this system. Keep the last four digits only.'
      using errcode = 'check_violation';
  end if;
  if (d ->> 'purpose') is not null and (d ->> 'purpose') not in ('Operating', 'Payroll', 'Bond and construction', 'Activity funds', 'Investment', 'Other') then
    raise exception 'A bank account''s purpose is one of: Operating, Payroll, Bond and construction, Activity funds, Investment, Other. Got %', d ->> 'purpose'
      using errcode = 'check_violation';
  end if;
  -- Tex. Educ. Code § 45.206 and 19 Tex. Admin. Code § 109.51: a depository is selected by bid or by request
  -- for proposals, on the uniform form the State Board of Education prescribes.
  if (d ->> 'selected_by') is not null and (d ->> 'selected_by') not in ('Bid', 'Request for proposals') then
    raise exception 'A depository is selected by bid or by request for proposals (Tex. Educ. Code § 45.206; 19 Tex. Admin. Code § 109.51). Got %', d ->> 'selected_by'
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

create trigger records_bank_account_guard before insert or update of data, kind on records
  for each row when (new.kind = 'bank_account') execute function _bank_account_guard();

-- ---------------------------------------------------------------- 3. the official action

insert into authority_rules (action, role_min, note, org_id)
select 'finance.bank_account.save', 'Director',
       'Accounts Payable: record a bank account and the depository contract behind it. The board selects the depository (Tex. Educ. Code ch. 45, subch. G).', o.id
from organizations o
where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.bank_account.save');

-- Recording a bank account is a setup action with the board's selection behind it, so it sits at Director and
-- above rather than with whoever keys invoices. The depository fields are optional and record what the district
-- did; each one cites the law it comes from on screen.
create or replace function save_bank_account(p_key text, p_name text, p_bank text, p_purpose text,
  p_last4 text default null, p_cash_accounts text[] default null,
  p_depository_term_start date default null, p_depository_term_end date default null,
  p_selected_by text default null, p_board_action date default null,
  p_collateral_method text default null, p_surety_bond boolean default null,
  p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; rec uuid; saved jsonb; k text; acct uuid; bad text[] := '{}'; d jsonb;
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

  -- Tex. Educ. Code § 45.205: the contract term, and any extension, coincides with the district's fiscal year.
  -- Recorded and shown, never computed from: if the dates do not line up, say so and let a person decide.
  d := jsonb_strip_nulls(jsonb_build_object(
         'bank', trim(p_bank), 'purpose', p_purpose, 'last4', nullif(p_last4, ''),
         'depository_term_start', p_depository_term_start, 'depository_term_end', p_depository_term_end,
         'selected_by', p_selected_by, 'board_action', p_board_action,
         'collateral_method', nullif(trim(p_collateral_method), ''), 'surety_bond', p_surety_bond));

  -- Written here rather than through save_record(), which gates on holding a DEPARTMENT role. The board selects
  -- the depository, so the people who record it are the CFO and the Director over Accounts Payable -- and a
  -- chief holds no department role by design. authorize() above is the real check; this is the same reason
  -- control_account() writes its record directly in 0091.
  insert into records (kind, key, name, data, owner_stack, trace)
    values ('bank_account', p_key, trim(p_name), d, 'finance', p_caused_by)
  on conflict (org_id, kind, key) do update set name = excluded.name, data = excluded.data
    returning id into rec;
  saved := jsonb_build_object('allowed', true, 'id', rec, 'key', p_key);

  if p_cash_accounts is not null then
    delete from bank_cash_accounts where bank_account = rec;
    foreach k in array p_cash_accounts loop
      acct := record_id('account_code', k);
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
  return saved || jsonb_build_object(
    'cash_accounts', (select count(*) from bank_cash_accounts where bank_account = rec),
    'accounts_not_cash', case when cardinality(bad) = 0 then null else bad end,
    'term_matches_fiscal_year',
      case when p_depository_term_start is null or p_depository_term_end is null then null
           else extract(month from p_depository_term_start) = setting_num('fiscal_year_start_month')
                and p_depository_term_end = (p_depository_term_start + interval '2 years - 1 day')::date end);
end $$;

-- ---------------------------------------------------------------- 4. the cash position, both ways

-- Always from the journal. A bank account never keeps a balance of its own, so there is nothing to go stale.
create or replace view cash_by_fund with (security_invoker = true) as
select l.fund,
       (select f.name from fasrg_funds f where f.edition = fasrg_edition() and l.fund::int between f.low and f.high
         order by (f.high - f.low) limit 1) as fund_name,
       r.id as account, r.key as account_key,
       sum(l.debit) - sum(l.credit) as balance,
       sum(l.debit) as received, sum(l.credit) as paid_out,
       (select b.bank_account from bank_cash_accounts b where b.account = r.id) as bank_account
  from journal_lines l
  join journal_entries e on e.id = l.entry
  join records r on r.id = l.account
 where e.status = 'Posted' and r.kind = 'account_code'
   and r.data -> 'fasrg' ->> 'object' = control_object('cash')
 group by l.fund, r.id, r.key;

create or replace view cash_by_bank_account with (security_invoker = true) as
select b.id as bank_account, b.key, b.name,
       b.data ->> 'bank' as bank, b.data ->> 'purpose' as purpose, b.data ->> 'last4' as last4,
       count(distinct m.account) as cash_accounts,
       coalesce(sum(c.balance), 0) as balance
  from records b
  left join bank_cash_accounts m on m.bank_account = b.id
  left join cash_by_fund c on c.account = m.account
 where b.kind = 'bank_account'
 group by b.id, b.key, b.name, b.data;

-- Cash the ledger holds that no bank account claims. A number worth seeing rather than hiding: it means a fund
-- is holding cash and nobody has said which bank it is in, so it cannot be reconciled.
create or replace function cash_not_in_a_bank_account()
returns table (fund text, account uuid, account_key text, balance numeric)
language sql stable security definer set search_path = public as $$
  select c.fund, c.account, c.account_key, c.balance from cash_by_fund c
   where c.bank_account is null and c.balance <> 0
   order by c.fund
$$;

-- ---------------------------------------------------------------- 5. bulk load

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''bank_accounts''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'bank_accounts' then
    perform _ok(save_bank_account(_cell(r,'key'), _cell(r,'name'), _cell(r,'bank'), _cell(r,'purpose'),
      _cell(r,'last4'),
      case when _cell(r,'cash_accounts') is null then null
           else string_to_array(replace(_cell(r,'cash_accounts'), ' ', ''), ',') end,
      nullif(_cell(r,'depository_term_start'), '')::date, nullif(_cell(r,'depository_term_end'), '')::date,
      _cell(r,'selected_by'), nullif(_cell(r,'board_action'), '')::date,
      _cell(r,'collateral_method'),
      case lower(coalesce(_cell(r,'surety_bond'), '')) when '' then null when 'yes' then true when 'true' then true else false end));
    return 'Saved bank account ' || _cell(r,'key');
  when 'account_codes' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('bank_accounts', 'Bank accounts', 'The district''s bank accounts, and which fund cash accounts each one holds. Keep the last four digits only: the full account and routing numbers are deliberately not stored in this system. The depository contract fields are optional and record what the district did (Tex. Educ. Code ch. 45, subch. G).', 'Accounts Payable (Director)', '[{"name": "key", "required": true, "type": "text", "help": "The district''s own short key for the account.", "example": "OPER"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Operating account"}, {"name": "bank", "required": true, "type": "text", "help": "The depository bank.", "example": "First National Bank"}, {"name": "purpose", "required": false, "type": "text", "help": "Operating, Payroll, Bond and construction, Activity funds, Investment or Other.", "example": "Operating"}, {"name": "last4", "required": false, "type": "4 digits", "help": "The last four digits only. Anything longer is refused.", "example": "4417"}, {"name": "cash_accounts", "required": false, "type": "text", "help": "The keys of the fund cash accounts this bank account holds, separated by commas. A cash account belongs to one bank account.", "example": "199-1110,101-1110"}, {"name": "depository_term_start", "required": false, "type": "date", "help": "The depository contract term coincides with the fiscal year (Tex. Educ. Code 45.205) and runs two years.", "example": "2025-07-01"}, {"name": "depository_term_end", "required": false, "type": "date", "help": "", "example": "2027-06-30"}, {"name": "selected_by", "required": false, "type": "text", "help": "Bid or Request for proposals (Tex. Educ. Code 45.206; 19 TAC 109.51).", "example": "Request for proposals"}, {"name": "board_action", "required": false, "type": "date", "help": "When the board selected this depository.", "example": "2025-05-19"}, {"name": "collateral_method", "required": false, "type": "text", "help": "The collateral method the district elected (Tex. Gov''t Code ch. 2257). Free text: the list of methods is not verified in this system.", "example": "Pledged securities"}, {"name": "surety_bond", "required": false, "type": "yes or no", "help": "Whether a Texas School Depository Surety Bond is in place (Tex. Educ. Code 45.208).", "example": "no"}]'::jsonb, 8)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who,
  columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
