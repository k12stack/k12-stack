-- 0135 BF-23: activity funds. MONEY.
--
-- Source: the FASRG Version 20 activity fund section is not in the supplied pack (FASRG-20/SOURCE.md lists it as
-- unread): UNVERIFIED — LEGAL REVIEW REQUIRED. So this stack supplies no fund code. A campus sub-account sits inside
-- an account the district already has in its own chart, and the screen says the fund treatment is unverified.
--
--   activity_accounts        a campus sub-account: campus, name, sponsor, and the district's own account it sits in
--   activity_cash_counts     money collected, counted by two different people; the second count posts the receipt
--   activity_receipts        money in: debit the fund's cash, credit the sub-account's account
--   activity_disbursements   a request to pay a vendor from a sub-account; approved by someone other than the requester,
--                            in the campus's scope or finance. Approval makes an invoice, ready to pay, on the sub-account's
--                            account, paid in a payment run. A sub-account cannot be overspent unless the district's
--                            setting activity_overspend_allowed is true.
--   activity_statement(..)   the month for a sub-account: opening balance, money in, money out, closing balance
-- Campus bookkeepers see only their campus (campus_scope, the employee-side answer; this is not student data).

create table activity_accounts (
  id          text not null check (id ~ '^[A-Z0-9-]{2,20}$'),
  campus      uuid not null references records(id),       -- the campus location, as campus_scope answers
  name        text not null check (length(trim(name)) > 0),
  sponsor     uuid references people(id),
  gl_account  uuid not null references records(id),       -- the district's own account the sub-account sits in
  active      boolean not null default true,
  created_by  uuid references people(id),
  created_at  timestamptz not null default now()
);
select _org_table('activity_accounts');
select _legal_hold_guard_on('activity_accounts');
alter table activity_accounts add primary key (org_id, id);

create sequence if not exists activity_seq start 1;
create table activity_cash_counts (
  id          text not null default 'CC-' || nextval('activity_seq'),
  account     text not null,
  collected_for text not null check (length(trim(collected_for)) > 0),
  first_count numeric(14,2) not null check (first_count > 0),
  counted_by  uuid not null references people(id),
  counted_at  timestamptz not null default now(),
  second_count numeric(14,2),
  confirmed_by uuid references people(id),
  confirmed_at timestamptz,
  receipt     text,
  check (confirmed_by is null or confirmed_by <> counted_by)
);
select _org_table('activity_cash_counts');
select _legal_hold_guard_on('activity_cash_counts');
alter table activity_cash_counts add primary key (org_id, id);
alter table activity_cash_counts add foreign key (org_id, account) references activity_accounts (org_id, id);

create table activity_receipts (
  id          text not null default 'AFR-' || nextval('activity_seq'),
  account     text not null,
  received_on date not null default current_date,
  amount      numeric(14,2) not null check (amount > 0),
  description text not null,
  method      text not null default 'Cash',
  recorded_by uuid references people(id),
  journal_entry text,
  created_at  timestamptz not null default now()
);
select _org_table('activity_receipts');
select _legal_hold_guard_on('activity_receipts');
alter table activity_receipts add primary key (org_id, id);
alter table activity_receipts add foreign key (org_id, account) references activity_accounts (org_id, id);

create table activity_disbursements (
  id          text not null default 'AFD-' || nextval('activity_seq'),
  account     text not null,
  vendor      uuid not null references records(id),
  amount      numeric(14,2) not null check (amount > 0),
  purpose     text not null check (length(trim(purpose)) > 0),
  status      text not null default 'Requested' check (status in ('Requested', 'Approved', 'Denied')),
  requested_by uuid references people(id),
  requested_at timestamptz not null default now(),
  decided_by  uuid references people(id),
  decided_at  timestamptz,
  note        text,
  invoice     text
);
select _org_table('activity_disbursements');
select _legal_hold_guard_on('activity_disbursements');
alter table activity_disbursements add primary key (org_id, id);
alter table activity_disbursements add foreign key (org_id, account) references activity_accounts (org_id, id);
grant usage on sequence activity_seq to k12_app;

-- Who may work a sub-account: finance, or someone whose campus scope includes its campus.
create or replace function activity_in_scope(p_campus uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (finance_staff() or campus_scope(current_person_id()) @> array[p_campus])
$$;
grant execute on function activity_in_scope(uuid) to authenticated;

create policy activity_accounts_scope on activity_accounts for select to authenticated using ((select activity_in_scope(campus)));
create policy activity_cash_counts_scope on activity_cash_counts for select to authenticated
  using (exists (select 1 from activity_accounts a where a.id = account));
create policy activity_receipts_scope on activity_receipts for select to authenticated
  using (exists (select 1 from activity_accounts a where a.id = account));
create policy activity_disbursements_scope on activity_disbursements for select to authenticated
  using (exists (select 1 from activity_accounts a where a.id = account));

insert into authority_rules (action, role_min, note, org_id)
select 'finance.activity.setup', 'Specialist', 'Accounts Payable: open a campus activity sub-account inside an account the district already has', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.activity.setup');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'activity_overspend_allowed', 'false'::jsonb,
       'A district choice. The FASRG activity fund section has not been supplied, so this stack does not say whether overspending is allowed.',
       'Finance', 'Activity sub-accounts may go below zero',
       'When off, a disbursement larger than the sub-account''s balance (less requests waiting) is refused.', 'boolean', 'cfo'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'activity_overspend_allowed');

create or replace function activity_balance(p_account text) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select sum(amount) from activity_receipts where account = p_account), 0)
       - coalesce((select sum(amount) from activity_disbursements where account = p_account and status = 'Approved'), 0)
$$;

create or replace function save_activity_account(p_id text, p_campus_key text, p_name text, p_sponsor uuid, p_gl_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c uuid; g uuid;
begin
  a := authorize('finance.activity.setup', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into c from records where kind = 'location' and key = p_campus_key;
  select id into g from records where kind = 'account_code' and key = p_gl_key;
  if c is null or g is null then
    return jsonb_build_object('allowed', false, 'reason', 'The campus or the account is not on file. Choose a campus and an account from the district''s own chart.');
  end if;
  if coalesce(upper(trim(p_id)), '') !~ '^[A-Z0-9-]{2,20}$' or coalesce(trim(p_name), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A sub-account needs a short code (letters, numbers, dashes) and a name. Enter both.');
  end if;
  insert into activity_accounts (id, campus, name, sponsor, gl_account, created_by)
    values (upper(trim(p_id)), c, trim(p_name), p_sponsor, g, current_person_id())
  on conflict (org_id, id) do update set campus = excluded.campus, name = excluded.name, sponsor = excluded.sponsor, gl_account = excluded.gl_account;
  perform write_audit('finance.activity.setup', 'Allowed', format('%s %s at %s in %s', upper(trim(p_id)), trim(p_name), p_campus_key, p_gl_key));
  return a || jsonb_build_object('id', upper(trim(p_id)));
end $$;

create or replace function _activity_receipt(p_account text, p_amount numeric, p_description text, p_method text)
returns text language plpgsql security definer set search_path = public as $$
declare ac activity_accounts; rid text; fund text; cash uuid;
begin
  select * into ac from activity_accounts where id = p_account;
  select data -> 'fasrg' ->> 'fund' into fund from records where id = ac.gl_account;
  cash := control_account('cash', fund);
  insert into activity_receipts (account, amount, description, method, recorded_by) values (p_account, p_amount, p_description, p_method, current_person_id())
    returning id into rid;
  update activity_receipts set journal_entry = _post_two_line(rid, format('Activity %s: %s', p_account, p_description), cash, ac.gl_account, p_amount) where id = rid;
  return rid;
end $$;

-- Cash is counted twice, by two people. The first count is recorded; a different person counts again and confirms.
create or replace function count_activity_cash(p_account text, p_amount numeric, p_collected_for text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare ac activity_accounts; cid text;
begin
  select * into ac from activity_accounts where id = p_account and active;
  if not found or not activity_in_scope(ac.campus) then
    return refuse('finance.activity.count', 'Only staff at the sub-account''s campus, or finance, count its money. Ask the campus bookkeeper.', p_account);
  end if;
  if coalesce(p_amount, 0) <= 0 or coalesce(trim(p_collected_for), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The amount or what it was collected for is missing. Enter both.');
  end if;
  insert into activity_cash_counts (account, collected_for, first_count, counted_by) values (p_account, trim(p_collected_for), p_amount, current_person_id())
    returning id into cid;
  perform write_audit('finance.activity.count', 'Allowed', format('%s first count on %s: %s', cid, p_account, p_amount));
  return jsonb_build_object('allowed', true, 'id', cid, 'next', 'A second person counts it again and confirms.');
end $$;

create or replace function confirm_activity_count(p_count text, p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c activity_cash_counts; ac activity_accounts; rid text;
begin
  select * into c from activity_cash_counts where id = p_count for update;
  if not found or c.confirmed_by is not null then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for a second count. It may be confirmed already.', p_count));
  end if;
  select * into ac from activity_accounts where id = c.account;
  if not activity_in_scope(ac.campus) then
    return refuse('finance.activity.count', 'Only staff at the sub-account''s campus, or finance, count its money. Ask the campus bookkeeper.', p_count);
  end if;
  if c.counted_by = current_person_id() then
    return refuse('finance.activity.count', 'You made the first count. A second person counts the money again.', p_count);
  end if;
  if p_amount is distinct from c.first_count then
    return jsonb_build_object('allowed', false, 'reason', format('Your count of $%s does not match the first count of $%s. Count it again together before it is receipted.',
      to_char(coalesce(p_amount, 0), 'FM999,999,990.00'), to_char(c.first_count, 'FM999,999,990.00')));
  end if;
  rid := _activity_receipt(c.account, c.first_count, c.collected_for, 'Cash');
  update activity_cash_counts set second_count = p_amount, confirmed_by = current_person_id(), confirmed_at = now(), receipt = rid where id = c.id;
  perform write_audit('finance.activity.count', 'Allowed', format('%s confirmed; receipt %s', c.id, rid));
  return jsonb_build_object('allowed', true, 'id', c.id, 'receipt', rid, 'balance', activity_balance(c.account));
end $$;

-- Checks and other money that needs no count: one person, in scope.
create or replace function record_activity_receipt(p_account text, p_amount numeric, p_description text, p_method text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare ac activity_accounts; rid text;
begin
  select * into ac from activity_accounts where id = p_account and active;
  if not found or not activity_in_scope(ac.campus) then
    return refuse('finance.activity.receipt', 'Only staff at the sub-account''s campus, or finance, record its money. Ask the campus bookkeeper.', p_account);
  end if;
  if coalesce(p_method, 'Cash') = 'Cash' then
    return jsonb_build_object('allowed', false, 'reason', 'Cash is counted by two people. Use Count cash, and a second person confirms it.');
  end if;
  if coalesce(p_amount, 0) <= 0 or coalesce(trim(p_description), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The amount or what it was for is missing. Enter both.');
  end if;
  rid := _activity_receipt(p_account, p_amount, trim(p_description), p_method);
  return jsonb_build_object('allowed', true, 'id', rid, 'balance', activity_balance(p_account));
end $$;

create or replace function request_activity_disbursement(p_account text, p_vendor_key text, p_amount numeric, p_purpose text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare ac activity_accounts; v uuid; avail numeric; did text;
begin
  select * into ac from activity_accounts where id = p_account and active;
  if not found or not activity_in_scope(ac.campus) then
    return refuse('finance.activity.disburse', 'Only staff at the sub-account''s campus, or finance, ask to spend from it. Ask the sponsor.', p_account);
  end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s. Ask purchasing to add the vendor.', p_vendor_key)); end if;
  if coalesce(p_amount, 0) <= 0 or coalesce(trim(p_purpose), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The amount or what it is for is missing. Enter both.');
  end if;
  avail := activity_balance(p_account) - coalesce((select sum(amount) from activity_disbursements where account = p_account and status = 'Requested'), 0);
  if p_amount > avail and not coalesce((select (value #>> '{}')::boolean from settings where key = 'activity_overspend_allowed'), false) then
    return refuse('finance.activity.disburse', format('%s has $%s available after requests waiting. The district does not allow a sub-account to go below zero.', p_account, to_char(avail, 'FM999,999,990.00')), p_account);
  end if;
  insert into activity_disbursements (account, vendor, amount, purpose, requested_by) values (p_account, v, p_amount, trim(p_purpose), current_person_id())
    returning id into did;
  perform write_audit('finance.activity.disburse', 'Allowed', format('%s from %s: %s to %s', did, p_account, p_amount, p_vendor_key));
  return jsonb_build_object('allowed', true, 'id', did, 'available', avail - p_amount);
end $$;

create or replace function decide_activity_disbursement(p_id text, p_approve boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare d activity_disbursements; ac activity_accounts; me uuid := current_person_id(); iid text; avail numeric;
begin
  select * into d from activity_disbursements where id = p_id for update;
  if not found or d.status <> 'Requested' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for a decision. It was decided already.', p_id));
  end if;
  select * into ac from activity_accounts where id = d.account;
  if not activity_in_scope(ac.campus) then
    return refuse('finance.activity.approve', 'Only staff at the sub-account''s campus, or finance, approve its spending. Ask the principal or the bookkeeper.', p_id);
  end if;
  if me = d.requested_by then
    return refuse('finance.activity.approve', 'No one approves their own request. Someone else at the campus, or finance, approves it.', p_id);
  end if;
  if not p_approve then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A denial needs a reason. Say why, for the sponsor.'); end if;
    update activity_disbursements set status = 'Denied', decided_by = me, decided_at = now(), note = trim(p_note) where id = p_id;
    return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Denied');
  end if;
  avail := activity_balance(d.account);
  if d.amount > avail and not coalesce((select (value #>> '{}')::boolean from settings where key = 'activity_overspend_allowed'), false) then
    return refuse('finance.activity.approve', format('%s has $%s. The district does not allow a sub-account to go below zero.', d.account, to_char(avail, 'FM999,999,990.00')), p_id);
  end if;
  iid := _ready_invoice(d.vendor, d.id, current_date, ac.gl_account, d.amount, format('Activity %s: %s', d.account, d.purpose), d.requested_by, me);
  update activity_disbursements set status = 'Approved', decided_by = me, decided_at = now(), invoice = iid, note = nullif(trim(p_note), '') where id = p_id;
  perform write_audit('finance.activity.approve', 'Allowed', format('%s approved: %s; invoice %s', p_id, d.amount, iid));
  return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Approved', 'invoice', iid, 'balance', activity_balance(d.account));
end $$;

create or replace function activity_statement(p_account text, p_month date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ac activity_accounts; m0 date := date_trunc('month', p_month)::date; m1 date := (date_trunc('month', p_month) + interval '1 month')::date;
        opening numeric; ins numeric; outs numeric;
begin
  select * into ac from activity_accounts where id = p_account;
  if not found or not activity_in_scope(ac.campus) then
    return jsonb_build_object('allowed', false, 'reason', 'That sub-account is not one you can see. Choose one at your campus.');
  end if;
  opening := coalesce((select sum(amount) from activity_receipts where account = p_account and received_on < m0), 0)
           - coalesce((select sum(amount) from activity_disbursements where account = p_account and status = 'Approved' and decided_at::date < m0), 0);
  ins := coalesce((select sum(amount) from activity_receipts where account = p_account and received_on >= m0 and received_on < m1), 0);
  outs := coalesce((select sum(amount) from activity_disbursements where account = p_account and status = 'Approved' and decided_at::date >= m0 and decided_at::date < m1), 0);
  return jsonb_build_object('allowed', true, 'account', p_account, 'name', ac.name, 'month', m0, 'opening', opening, 'in', ins, 'out', outs, 'closing', opening + ins - outs);
end $$;
grant execute on function activity_statement(text, date) to authenticated;

select _hand_functions_to_app();
