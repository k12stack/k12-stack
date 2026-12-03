-- 0136 BF-24: investments.
--
-- Sources. The owner supplied a PFIA build specification on 2026-12-03 (docs/knowledge-base/business-finance-sources/
-- PFIA-SPEC/SOURCE.md). It is a research map, not the statute: it says itself that every rule must be checked against
-- the current text of Government Code chapter 2256, and that text could not be retrieved here. So no section of the
-- statute is encoded as a rule. What is enforced comes from the district's own adopted investment policy, which must
-- be uploaded and attested before anything is invested (principle 5, and the owner: "the policy needed is local, so
-- ensure it is loaded upon implementation"). Statutory eligibility of an instrument is always a manual review.
--
--   investment_policies        the district's adopted policy: version, board action, the uploaded document, the next
--                              annual review, the instrument types it allows (in its own words) and its longest maturity.
--                              Attested by the chief over finance; a new one supersedes the old.
--   investment_officers        designated by board action, with an optional delegated limit
--   investment_counterparties  brokers, banks, pools and issuers the district approved, until when, and the signed
--                              acknowledgment of the policy on file
--   investments                each holding. Recorded by an investment officer after the pre-trade checks; approved
--                              by a second person; then posted: the investment account and the fund's cash.
--   check_investment(...)      the pre-trade findings, each with its severity: BLOCK, HIGH, WARNING or REVIEW
--   post_investment_interest   interest into the fund's cash and the district's revenue account
--   investments_tie()          holdings against the ledger, per fund
--   investment_reports         the periodic report: a frozen snapshot, signed by every investment officer, delivered to
--                              the board and the superintendent. Its required contents are taken from the supplied
--                              specification and are UNVERIFIED — LEGAL REVIEW REQUIRED.

create sequence if not exists investment_seq start 1;
grant usage on sequence investment_seq to k12_app;

create table investment_policies (
  id             text not null default 'IP-' || nextval('investment_seq'),
  version        text not null check (length(trim(version)) > 0),
  adopted_on     date not null,
  board_action   text not null check (length(trim(board_action)) > 0),
  document       uuid not null references documents(id),
  next_review_on date not null,
  allowed_types  text[] not null check (cardinality(allowed_types) > 0),
  max_maturity_days int check (max_maturity_days is null or max_maturity_days > 0),
  status         text not null default 'Attested' check (status in ('Attested', 'Superseded')),
  attested_by    uuid not null references people(id),
  attested_at    timestamptz not null default now()
);
select _org_table('investment_policies');
select _legal_hold_guard_on('investment_policies');
alter table investment_policies add primary key (org_id, id);
create unique index investment_policies_one on investment_policies (org_id) where status = 'Attested';

create table investment_officers (
  person          uuid not null references people(id),
  board_action    text not null check (length(trim(board_action)) > 0),
  starts          date not null,
  ends            date,
  delegated_limit numeric(16,2) check (delegated_limit is null or delegated_limit > 0),
  designated_by   uuid references people(id),
  designated_at   timestamptz not null default now()
);
select _org_table('investment_officers');
select _legal_hold_guard_on('investment_officers');
alter table investment_officers add primary key (org_id, person, starts);

create table investment_counterparties (
  id              text not null,
  name            text not null,
  kind            text not null check (kind in ('Broker or dealer', 'Bank', 'Investment pool', 'Issuer', 'Custodian', 'Investment manager')),
  approved_action text,
  approved_on     date,
  expires_on      date,
  acknowledgment  uuid references documents(id),   -- the signed acknowledgment of the district's policy
  active          boolean not null default true,
  saved_by        uuid references people(id),
  saved_at        timestamptz not null default now()
);
select _org_table('investment_counterparties');
select _legal_hold_guard_on('investment_counterparties');
alter table investment_counterparties add primary key (org_id, id);

create table investments (
  id            text not null default 'INV-' || nextval('investment_seq'),
  identifier    text not null,
  instrument    text not null,
  counterparty  text not null,
  gl_account    uuid not null references records(id),   -- the district's investment account (1xxx) in the fund
  fund          text not null,
  principal     numeric(16,2) not null check (principal > 0),
  market_value  numeric(16,2),
  market_as_of  date,
  rate          numeric(9,6),
  purchase_date date not null,
  maturity_date date,
  rating        text,
  status        text not null default 'Pending approval' check (status in ('Pending approval', 'Held', 'Matured', 'Sold', 'Withdrawn')),
  policy        text not null,
  findings      jsonb not null default '[]',
  recorded_by   uuid references people(id),
  approved_by   uuid references people(id),
  approved_at   timestamptz,
  journal_entry text,
  created_at    timestamptz not null default now()
);
select _org_table('investments');
select _legal_hold_guard_on('investments');
alter table investments add primary key (org_id, id);
create unique index investments_identifier on investments (org_id, identifier) where status in ('Pending approval', 'Held');

create table investment_reports (
  id            text not null default 'IR-' || nextval('investment_seq'),
  period_start  date not null,
  period_end    date not null check (period_end >= period_start),
  snapshot      jsonb not null,
  status        text not null default 'Prepared' check (status in ('Prepared', 'Signed', 'Delivered')),
  board_on      date,
  ceo_on        date,
  prepared_by   uuid references people(id),
  prepared_at   timestamptz not null default now()
);
select _org_table('investment_reports');
select _legal_hold_guard_on('investment_reports');
alter table investment_reports add primary key (org_id, id);

create table investment_report_signatures (
  report    text not null,
  person    uuid not null references people(id),
  signed_at timestamptz not null default now()
);
select _org_table('investment_report_signatures');
alter table investment_report_signatures add primary key (org_id, report, person);

-- ------------------------------------------------------------------ helpers
create or replace function is_investment_officer(p_person uuid default null, p_on date default current_date) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from investment_officers where person = coalesce(p_person, current_person_id()) and starts <= p_on and (ends is null or ends >= p_on))
$$;
grant execute on function is_investment_officer(uuid, date) to authenticated;

create or replace function _finance_chief_is_me() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and chief_over(current_person_id(), dept_for('accounts_payable'))
$$;

do $$ declare t text; begin
  foreach t in array array['investment_policies', 'investment_officers', 'investment_counterparties', 'investments', 'investment_reports', 'investment_report_signatures'] loop
    execute format('create policy %I on %I for select to authenticated using ((select finance_staff()) or (select is_investment_officer()))', t || '_read', t);
  end loop;
end $$;

-- ------------------------------------------------------------------ the district's policy, loaded first
create or replace function attest_investment_policy(p_version text, p_adopted_on date, p_board_action text, p_document uuid,
  p_next_review_on date, p_allowed_types text[], p_max_maturity_days int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare pid text; types text[];
begin
  if not _finance_chief_is_me() then
    return refuse('finance.investment.policy', 'Only the chief over finance attests the district''s investment policy. Ask the CFO.', p_version);
  end if;
  select array_agg(distinct trim(t)) into types from unnest(p_allowed_types) t where coalesce(trim(t), '') <> '';
  if coalesce(trim(p_version), '') = '' or p_adopted_on is null or coalesce(trim(p_board_action), '') = '' or p_next_review_on is null or cardinality(coalesce(types, '{}')) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The policy needs its version, adoption date, board action, next review date and the investment types it allows. Fill in each one from the adopted policy.');
  end if;
  if p_document is null or not exists (select 1 from documents where id = p_document) then
    return jsonb_build_object('allowed', false, 'reason', 'Upload the adopted policy first. Nothing is attested without the document.');
  end if;
  if p_adopted_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'The adoption date is in the future. Attest the policy after the board adopts it.');
  end if;
  update investment_policies set status = 'Superseded' where status = 'Attested';
  insert into investment_policies (version, adopted_on, board_action, document, next_review_on, allowed_types, max_maturity_days, attested_by)
    values (trim(p_version), p_adopted_on, trim(p_board_action), p_document, p_next_review_on, types, p_max_maturity_days, current_person_id())
    returning id into pid;
  perform _seal_papers('investment_policy', pid, 'attested', current_person_id());
  perform write_audit('finance.investment.policy', 'Allowed', format('%s attested: version %s, %s', pid, trim(p_version), trim(p_board_action)));
  return jsonb_build_object('allowed', true, 'id', pid);
end $$;

create or replace function designate_investment_officer(p_person uuid, p_board_action text, p_starts date, p_ends date default null, p_limit numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _finance_chief_is_me() then
    return refuse('finance.investment.officer', 'Only the chief over finance records the board''s designation of an investment officer. Ask the CFO.', p_person::text);
  end if;
  if p_person is null or coalesce(trim(p_board_action), '') = '' or p_starts is null then
    return jsonb_build_object('allowed', false, 'reason', 'Name the person, the board action that designates them and the start date. Fill in each one.');
  end if;
  insert into investment_officers (person, board_action, starts, ends, delegated_limit, designated_by)
    values (p_person, trim(p_board_action), p_starts, p_ends, p_limit, current_person_id())
  on conflict (org_id, person, starts) do update set board_action = excluded.board_action, ends = excluded.ends, delegated_limit = excluded.delegated_limit;
  perform write_audit('finance.investment.officer', 'Allowed', format('Investment officer from %s under %s', p_starts, trim(p_board_action)));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_investment_counterparty(p_id text, p_name text, p_kind text, p_approved_action text, p_approved_on date, p_expires_on date, p_acknowledgment uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not (_finance_chief_is_me() or is_investment_officer()) then
    return refuse('finance.investment.counterparty', 'Only an investment officer or the chief over finance records an approved counterparty. Ask one of them.', p_id);
  end if;
  if coalesce(trim(p_id), '') = '' or coalesce(trim(p_name), '') = '' or p_kind not in ('Broker or dealer', 'Bank', 'Investment pool', 'Issuer', 'Custodian', 'Investment manager') then
    return jsonb_build_object('allowed', false, 'reason', 'A counterparty needs a short code, its legal name and what kind it is. Fill in each one.');
  end if;
  insert into investment_counterparties (id, name, kind, approved_action, approved_on, expires_on, acknowledgment, saved_by)
    values (upper(trim(p_id)), trim(p_name), p_kind, nullif(trim(p_approved_action), ''), p_approved_on, p_expires_on, p_acknowledgment, current_person_id())
  on conflict (org_id, id) do update set name = excluded.name, kind = excluded.kind, approved_action = excluded.approved_action, approved_on = excluded.approved_on,
    expires_on = excluded.expires_on, acknowledgment = coalesce(excluded.acknowledgment, investment_counterparties.acknowledgment), saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('finance.investment.counterparty', 'Allowed', format('%s %s (%s) approved %s to %s', upper(trim(p_id)), trim(p_name), p_kind, p_approved_on, p_expires_on));
  return jsonb_build_object('allowed', true, 'id', upper(trim(p_id)));
end $$;

-- ------------------------------------------------------------------ pre-trade checks
create or replace function check_investment(p_instrument text, p_counterparty text, p_principal numeric, p_purchase_date date, p_maturity_date date,
                                            p_officer uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pol investment_policies; cp investment_counterparties; off investment_officers; f jsonb := '[]'; me uuid := coalesce(p_officer, current_person_id());
  src text;
begin
  select * into pol from investment_policies where status = 'Attested';
  if not found then
    return jsonb_build_array(jsonb_build_object('rule', 'District policy loaded', 'severity', 'BLOCK', 'actual', 'No attested policy',
      'expected', 'The district''s adopted investment policy is uploaded and attested', 'source', 'District investment policy',
      'fix', 'The chief over finance uploads the adopted policy and attests it.'));
  end if;
  src := format('District investment policy %s (%s)', pol.version, pol.board_action);
  if pol.next_review_on < current_date then
    f := f || jsonb_build_object('rule', 'Annual review of the policy', 'severity', 'HIGH', 'actual', format('Review was due %s', pol.next_review_on),
      'expected', 'The board reviews the policy by its next review date', 'source', src, 'fix', 'Take the policy to the board and attest the reviewed version.');
  end if;
  if not (p_instrument = any (pol.allowed_types)) then
    f := f || jsonb_build_object('rule', 'Instrument allowed by the district', 'severity', 'BLOCK', 'actual', coalesce(p_instrument, 'none'),
      'expected', array_to_string(pol.allowed_types, '; '), 'source', src, 'fix', 'Choose an instrument the district''s policy allows.');
  end if;
  if pol.max_maturity_days is not null and p_maturity_date is not null and p_maturity_date - p_purchase_date > pol.max_maturity_days then
    f := f || jsonb_build_object('rule', 'Longest maturity', 'severity', 'BLOCK', 'actual', format('%s days', p_maturity_date - p_purchase_date),
      'expected', format('At most %s days', pol.max_maturity_days), 'source', src, 'fix', 'Choose a shorter maturity.');
  end if;
  select * into cp from investment_counterparties where id = p_counterparty and active;
  if not found or cp.approved_on is null or cp.approved_action is null or (cp.expires_on is not null and cp.expires_on < p_purchase_date) then
    f := f || jsonb_build_object('rule', 'Counterparty approved and current', 'severity', 'BLOCK',
      'actual', case when cp.id is null then 'Not on the district''s list' when cp.approved_on is null then 'No approval recorded' else format('Approval ended %s', cp.expires_on) end,
      'expected', 'On the district''s approved list, with the approval in force', 'source', src, 'fix', 'Have the board or committee approve the counterparty, and record it.');
  elsif cp.kind in ('Broker or dealer', 'Investment pool', 'Investment manager') and cp.acknowledgment is null then
    f := f || jsonb_build_object('rule', 'Policy acknowledged by the counterparty', 'severity', 'BLOCK', 'actual', 'No signed acknowledgment on file',
      'expected', 'The counterparty''s signed acknowledgment of the district''s policy is uploaded', 'source', 'PFIA specification supplied 2026-12-03 (UNVERIFIED — LEGAL REVIEW REQUIRED)',
      'fix', 'Send the policy to the counterparty and upload the signed acknowledgment.');
  end if;
  select * into off from investment_officers where person = me and starts <= p_purchase_date and (ends is null or ends >= p_purchase_date) order by starts desc limit 1;
  if not found then
    f := f || jsonb_build_object('rule', 'Investment officer', 'severity', 'BLOCK', 'actual', 'Not a designated investment officer on the purchase date',
      'expected', 'Designated by the board', 'source', src, 'fix', 'An investment officer records the investment.');
  elsif off.delegated_limit is not null and p_principal > off.delegated_limit then
    f := f || jsonb_build_object('rule', 'Delegated limit', 'severity', 'BLOCK', 'actual', p_principal, 'expected', format('At most %s', off.delegated_limit),
      'source', off.board_action, 'fix', 'An officer with a higher limit records it, or the board raises the limit.');
  end if;
  f := f || jsonb_build_object('rule', 'Eligible under state law', 'severity', 'REVIEW', 'actual', coalesce(p_instrument, 'none'),
    'expected', 'Authorized by Government Code chapter 2256 with every condition for that instrument met',
    'source', 'Not encoded: the statute text has not been supplied (UNVERIFIED — LEGAL REVIEW REQUIRED)', 'fix', 'The approver confirms eligibility against the statute.');
  return f;
end $$;
grant execute on function check_investment(text, text, numeric, date, date, uuid) to authenticated;

create or replace function record_investment(p_identifier text, p_instrument text, p_counterparty text, p_gl_key text, p_principal numeric,
  p_purchase_date date, p_maturity_date date default null, p_rate numeric default null, p_rating text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare g uuid; fund text; f jsonb; iid text; pol text;
begin
  if not is_investment_officer(current_person_id(), coalesce(p_purchase_date, current_date)) then
    return refuse('finance.investment.record', 'Only a designated investment officer records an investment. Ask the board to designate you, or ask an officer.', p_identifier);
  end if;
  select id, data -> 'fasrg' ->> 'fund' into g, fund from records where kind = 'account_code' and key = p_gl_key;
  if g is null or fasrg_class((select data -> 'fasrg' from records where id = g)) <> 'asset' then
    return jsonb_build_object('allowed', false, 'reason', 'Choose the district''s investment account (a 1xxx account) for the fund. Investments are held in an asset account.');
  end if;
  if coalesce(trim(p_identifier), '') = '' or coalesce(p_principal, 0) <= 0 or p_purchase_date is null or p_purchase_date > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'The investment needs an identifier, the amount and a purchase date that has come. Fill in each one.');
  end if;
  if exists (select 1 from investments where identifier = trim(p_identifier) and status in ('Pending approval', 'Held')) then
    return jsonb_build_object('allowed', false, 'reason', format('%s is already held. Each active investment identifier is used once.', trim(p_identifier)));
  end if;
  f := check_investment(p_instrument, upper(p_counterparty), p_principal, p_purchase_date, p_maturity_date);
  if exists (select 1 from jsonb_array_elements(f) x where x ->> 'severity' = 'BLOCK') then
    perform write_audit('finance.investment.record', 'Denied', format('%s blocked by the pre-trade checks', trim(p_identifier)));
    return jsonb_build_object('allowed', false, 'findings', f,
      'reason', format('The pre-trade checks blocked it: %s. Each finding says what fixes it.',
                       (select string_agg(x ->> 'rule', '; ') from jsonb_array_elements(f) x where x ->> 'severity' = 'BLOCK')));
  end if;
  select id into pol from investment_policies where status = 'Attested';
  insert into investments (identifier, instrument, counterparty, gl_account, fund, principal, market_value, market_as_of, rate, purchase_date, maturity_date, rating, policy, findings, recorded_by)
    values (trim(p_identifier), p_instrument, upper(p_counterparty), g, fund, p_principal, p_principal, p_purchase_date, p_rate, p_purchase_date, p_maturity_date, nullif(trim(p_rating), ''), pol, f, current_person_id())
    returning id into iid;
  perform write_audit('finance.investment.record', 'Allowed', format('%s: %s %s, %s', iid, p_instrument, trim(p_identifier), p_principal));
  return jsonb_build_object('allowed', true, 'id', iid, 'findings', f, 'next', 'A second person approves it, confirming eligibility under state law.');
end $$;

-- A second person (another officer or the chief over finance) approves; the money then moves in the books.
create or replace function approve_investment(p_id text, p_eligibility_confirmed boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i investments; cash uuid; je text; f jsonb;
begin
  select * into i from investments where id = p_id for update;
  if not found or i.status <> 'Pending approval' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for approval. It may be approved already.', p_id));
  end if;
  if current_person_id() = i.recorded_by then
    return refuse('finance.investment.approve', 'Whoever recorded an investment does not approve it. Another investment officer or the chief over finance approves it.', p_id);
  end if;
  if not (is_investment_officer() or _finance_chief_is_me()) then
    return refuse('finance.investment.approve', 'Only another investment officer or the chief over finance approves an investment. Ask one of them.', p_id);
  end if;
  if not coalesce(p_eligibility_confirmed, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Confirm the instrument is eligible under state law. The system does not decide that; you do.');
  end if;
  f := check_investment(i.instrument, i.counterparty, i.principal, i.purchase_date, i.maturity_date, i.recorded_by);
  if exists (select 1 from jsonb_array_elements(f) x where x ->> 'severity' = 'BLOCK') then
    return jsonb_build_object('allowed', false, 'findings', f, 'reason', 'Something changed since it was recorded and the checks now block it. Read the findings.');
  end if;
  cash := control_account('cash', i.fund);
  je := _post_two_line(i.id, format('Investment %s: %s', i.identifier, i.instrument), i.gl_account, cash, i.principal, i.purchase_date);
  update investments set status = 'Held', approved_by = current_person_id(), approved_at = now(), journal_entry = je, findings = f where id = i.id;
  perform _publish('finance.investment.purchased', jsonb_build_object('investment', i.id, 'fund', i.fund, 'principal', i.principal), null);
  perform write_audit('finance.investment.approve', 'Allowed', format('%s approved and posted as %s', i.id, je));
  return jsonb_build_object('allowed', true, 'id', i.id, 'journal_entry', je);
end $$;

create or replace function post_investment_interest(p_id text, p_amount numeric, p_on date, p_revenue_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i investments; rev uuid; je text;
begin
  if not is_investment_officer() then
    return refuse('finance.investment.interest', 'Only an investment officer posts investment earnings. Ask an officer.', p_id);
  end if;
  select * into i from investments where id = p_id;
  if not found or i.status <> 'Held' then return jsonb_build_object('allowed', false, 'reason', format('%s is not held. Earnings post to a held investment.', p_id)); end if;
  select id into rev from records where kind = 'account_code' and key = p_revenue_key;
  if rev is null or fasrg_class((select data -> 'fasrg' from records where id = rev)) <> 'revenue' or (select data -> 'fasrg' ->> 'fund' from records where id = rev) <> i.fund then
    return jsonb_build_object('allowed', false, 'reason', format('Choose a revenue (5xxx) account in fund %s. Earnings stay in the fund that owns the investment.', i.fund));
  end if;
  if coalesce(p_amount, 0) <= 0 or p_on is null or p_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the amount earned and the date it was received. The date cannot be in the future.');
  end if;
  je := _post_two_line(i.id || '-interest-' || to_char(p_on, 'YYYYMMDD'), format('Earnings on %s', i.identifier), control_account('cash', i.fund), rev, p_amount, p_on);
  perform write_audit('finance.investment.interest', 'Allowed', format('%s earned %s on %s: %s', i.id, p_amount, p_on, je));
  return jsonb_build_object('allowed', true, 'journal_entry', je);
end $$;

create or replace function mature_investment(p_id text, p_on date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i investments; je text;
begin
  if not is_investment_officer() then
    return refuse('finance.investment.mature', 'Only an investment officer records a maturity. Ask an officer.', p_id);
  end if;
  select * into i from investments where id = p_id for update;
  if not found or i.status <> 'Held' then return jsonb_build_object('allowed', false, 'reason', format('%s is not held. Only a held investment matures.', p_id)); end if;
  if p_on is null or p_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'Enter the day the money came back. It cannot be in the future.'); end if;
  je := _post_two_line(i.id || '-matured', format('Matured %s', i.identifier), control_account('cash', i.fund), i.gl_account, i.principal, p_on);
  update investments set status = 'Matured' where id = i.id;
  perform write_audit('finance.investment.mature', 'Allowed', format('%s matured on %s: %s', i.id, p_on, je));
  return jsonb_build_object('allowed', true, 'journal_entry', je);
end $$;

create or replace function save_market_value(p_id text, p_value numeric, p_as_of date)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not is_investment_officer() then
    return refuse('finance.investment.market', 'Only an investment officer records market values. Ask an officer.', p_id);
  end if;
  if coalesce(p_value, -1) < 0 or p_as_of is null then return jsonb_build_object('allowed', false, 'reason', 'The market value or its date is missing. Enter both.'); end if;
  update investments set market_value = p_value, market_as_of = p_as_of where id = p_id and status = 'Held';
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s is not held. Market values are kept for held investments.', p_id)); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Holdings against the ledger, per fund: the principal held, and the journal balance of the investment accounts used.
create or replace function investments_tie()
returns table (fund text, held numeric, ledger numeric, difference numeric)
language sql stable security definer set search_path = public as $$
  with h as (select i.fund, sum(i.principal) as held from investments i where i.status = 'Held' group by i.fund),
       l as (select jl.fund, sum(jl.debit - jl.credit) as ledger from journal_lines jl join journal_entries je on je.id = jl.entry
              where je.status = 'Posted' and jl.account in (select distinct gl_account from investments) group by jl.fund)
  select coalesce(h.fund, l.fund), coalesce(h.held, 0), coalesce(l.ledger, 0), coalesce(l.ledger, 0) - coalesce(h.held, 0)
    from h full join l on l.fund = h.fund
   where (select finance_staff()) or (select is_investment_officer())
$$;
grant execute on function investments_tie() to authenticated;

-- ------------------------------------------------------------------ the periodic report
create or replace function prepare_investment_report(p_start date, p_end date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare snap jsonb; rid text;
begin
  if not is_investment_officer() then
    return refuse('finance.investment.report', 'Only an investment officer prepares the investment report. Ask an officer.', p_end::text);
  end if;
  if p_start is null or p_end is null or p_end < p_start or p_end > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the period: a start, and an end that has passed. The end is the report date.');
  end if;
  snap := jsonb_build_object(
    'policy', (select jsonb_build_object('id', id, 'version', version, 'board_action', board_action) from investment_policies where status = 'Attested'),
    'by_fund', (select coalesce(jsonb_agg(x order by x ->> 'fund'), '[]') from (
        select jsonb_build_object('fund', i.fund,
          'beginning_book', sum(i.principal) filter (where i.purchase_date < p_start),
          'ending_book', sum(i.principal),
          'ending_market', sum(coalesce(i.market_value, i.principal)),
          'earnings', (select coalesce(sum(jl.credit), 0) from journal_lines jl join journal_entries je on je.id = jl.entry
                        where je.source like 'INV-%-interest-%' and je.status = 'Posted' and je.entry_date between p_start and p_end and jl.fund = i.fund)) x
          from investments i where i.status in ('Held', 'Matured') and i.purchase_date <= p_end and (i.status = 'Held' or i.maturity_date > p_end)
         group by i.fund) s),
    'holdings', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'identifier', i.identifier, 'instrument', i.instrument, 'counterparty', i.counterparty,
        'fund', i.fund, 'book', i.principal, 'market', i.market_value, 'market_as_of', i.market_as_of, 'purchased', i.purchase_date, 'matures', i.maturity_date,
        'rate', i.rate, 'rating', i.rating, 'findings', (select count(*) from jsonb_array_elements(i.findings) f where f ->> 'severity' in ('BLOCK', 'HIGH'))) order by i.maturity_date nulls last), '[]')
        from investments i where i.status = 'Held' and i.purchase_date <= p_end),
    'officers', (select coalesce(jsonb_agg(person), '[]') from investment_officers where starts <= p_end and (ends is null or ends >= p_end)),
    'contents_basis', 'Required contents taken from the PFIA specification supplied 2026-12-03, not the statute: UNVERIFIED — LEGAL REVIEW REQUIRED');
  insert into investment_reports (period_start, period_end, snapshot, prepared_by) values (p_start, p_end, snap, current_person_id()) returning id into rid;
  perform write_audit('finance.investment.report', 'Allowed', format('%s prepared for %s to %s', rid, p_start, p_end));
  return jsonb_build_object('allowed', true, 'id', rid);
end $$;

-- Every investment officer on the report date signs; then it is delivered to the board and the superintendent.
create or replace function sign_investment_report(p_id text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r investment_reports; missing int;
begin
  select * into r from investment_reports where id = p_id for update;
  if not found or r.status <> 'Prepared' then return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for signatures. It may be signed already.', p_id)); end if;
  if not (r.snapshot -> 'officers') ? current_person_id()::text then
    return refuse('finance.investment.report', 'Only the investment officers on the report date sign it. Ask one of them.', p_id);
  end if;
  insert into investment_report_signatures (report, person) values (p_id, current_person_id()) on conflict do nothing;
  select count(*) into missing from jsonb_array_elements_text(r.snapshot -> 'officers') o
   where not exists (select 1 from investment_report_signatures s where s.report = p_id and s.person = o::uuid);
  if missing = 0 then update investment_reports set status = 'Signed' where id = p_id; end if;
  return jsonb_build_object('allowed', true, 'id', p_id, 'signatures_missing', missing);
end $$;

create or replace function deliver_investment_report(p_id text, p_board_on date, p_ceo_on date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r investment_reports;
begin
  if not (is_investment_officer() or _finance_chief_is_me()) then
    return refuse('finance.investment.report', 'Only an investment officer or the chief over finance records delivery. Ask one of them.', p_id);
  end if;
  select * into r from investment_reports where id = p_id for update;
  if not found or r.status <> 'Signed' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not signed by every investment officer. It is complete only when each has signed.', p_id));
  end if;
  if p_board_on is null or p_ceo_on is null or greatest(p_board_on, p_ceo_on) > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'Enter both dates: when the board and when the superintendent received it. Neither can be in the future.');
  end if;
  update investment_reports set status = 'Delivered', board_on = p_board_on, ceo_on = p_ceo_on where id = p_id;
  perform _seal_papers('investment_report', p_id, 'delivered', current_person_id());
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

select _hand_functions_to_app();
