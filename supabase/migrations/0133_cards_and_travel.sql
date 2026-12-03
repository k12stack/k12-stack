-- 0133 BF-15: purchasing cards and travel. MONEY.
--
-- Source: the district's DEE(LOCAL) for mileage and per-diem rates is not supplied. So the rates are settings the
-- district enters with its own basis (travel_mileage_rate, travel_per_diem_day), empty until it does, and no screen
-- cites a policy. A mileage or per-diem line cannot be entered while its rate is empty.
--
-- Cards
--   purchasing_cards         a card: its holder, the last four digits only, the issuing bank (a vendor), a limit
--   card_statements / _lines a statement imported from the bank's CSV, one line per transaction
--   code_card_line           the holder (or Accounts Payable) codes each line to an account, with a receipt filed on
--                            the line (documents, kind card_line) or a note saying why there is none
--   approve_card_statement   someone other than the holder (finance.card.approve). The coded lines on each account
--                            become one invoice to the bank, ready to pay, posted like any approved invoice:
--                            expenditure and payable in that account's fund, so every entry balances per fund. The
--                            bank is paid in a payment run.
-- Travel
--   travel_requests          approved by the traveler's supervisor (up the reporting line) or Accounts Payable,
--                            never by the traveler
--   expense_reports / _lines mileage and per diem at the district's rates, other costs as spent
--   approve_expense_report   the same rule; it becomes an invoice to the employee as payee, ready to pay, and is
--                            reimbursed through a payment run
--   release_payment_run      now also refuses whoever created the employee record (hr_employees.created_by), and
--                            the employee, as releasers of their reimbursement (the rule for vendors, 0003)

create table purchasing_cards (
  id          text not null,
  holder      uuid not null references people(id),
  last4       text not null check (last4 ~ '^[0-9]{4}$'),
  issuer      uuid not null references records(id),         -- the bank, as a vendor
  card_limit  numeric(14,2) check (card_limit is null or card_limit > 0),
  active      boolean not null default true,
  created_by  uuid references people(id),
  created_at  timestamptz not null default now()
);
select _org_table('purchasing_cards');
alter table purchasing_cards add primary key (org_id, id);
create policy purchasing_cards_staff on purchasing_cards for select to authenticated using ((select finance_staff()) or holder = (select current_person_id()));

create sequence if not exists card_statement_seq start 1;
create table card_statements (
  id          text not null default 'CS-' || nextval('card_statement_seq'),
  card        text not null,
  period_end  date not null,
  status      text not null default 'Imported' check (status in ('Imported', 'Approved')),
  imported_by uuid references people(id),
  imported_at timestamptz not null default now(),
  approved_by uuid references people(id),
  approved_at timestamptz
);
select _org_table('card_statements');
select _legal_hold_guard_on('card_statements');
alter table card_statements add primary key (org_id, id);
alter table card_statements add foreign key (org_id, card) references purchasing_cards (org_id, id);
create unique index card_statements_once on card_statements (org_id, card, period_end);
grant usage on sequence card_statement_seq to k12_app;

create table card_lines (
  statement   text not null,
  line        int not null,
  posted_on   date not null,
  merchant    text not null,
  amount      numeric(14,2) not null check (amount <> 0),
  description text,
  account     uuid references records(id),
  purpose     text,
  no_receipt  text,                    -- why there is no receipt, when there is none
  coded_by    uuid references people(id),
  coded_at    timestamptz,
  invoice     text
);
select _org_table('card_lines');
select _legal_hold_guard_on('card_lines');
alter table card_lines add primary key (org_id, statement, line);
alter table card_lines add foreign key (org_id, statement) references card_statements (org_id, id);

create policy card_statements_staff on card_statements for select to authenticated
  using ((select finance_staff()) or exists (select 1 from purchasing_cards c where c.id = card and c.holder = (select current_person_id())));
create policy card_lines_staff on card_lines for select to authenticated
  using ((select finance_staff()) or exists (select 1 from card_statements s join purchasing_cards c on c.id = s.card
                                               where s.id = statement and c.holder = (select current_person_id())));

-- Whether a person reports to the caller, for the travel policies. It answers only about the caller.
create or replace function reports_to_me(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and reports_to(p_person, current_person_id())
$$;
grant execute on function reports_to_me(uuid) to authenticated;

create sequence if not exists travel_seq start 1;
create table travel_requests (
  id          text not null default 'TR-' || nextval('travel_seq'),
  traveler    uuid not null references people(id),
  purpose     text not null check (length(trim(purpose)) > 0),
  destination text not null check (length(trim(destination)) > 0),
  starts      date not null,
  ends        date not null check (ends >= starts),
  estimate    numeric(14,2) not null check (estimate >= 0),
  account     uuid not null references records(id),
  status      text not null default 'Requested' check (status in ('Requested', 'Approved', 'Denied')),
  decided_by  uuid references people(id),
  decided_at  timestamptz,
  note        text,
  created_at  timestamptz not null default now()
);
select _org_table('travel_requests');
select _legal_hold_guard_on('travel_requests');
alter table travel_requests add primary key (org_id, id);
create policy travel_requests_staff on travel_requests for select to authenticated
  using ((select finance_staff()) or traveler = (select current_person_id()) or (select reports_to_me(traveler)));
grant usage on sequence travel_seq to k12_app;

create sequence if not exists expense_report_seq start 1;
create table expense_reports (
  id          text not null default 'ER-' || nextval('expense_report_seq'),
  traveler    uuid not null references people(id),
  travel      text,
  account     uuid not null references records(id),
  status      text not null default 'Draft' check (status in ('Draft', 'Submitted', 'Approved', 'Returned')),
  submitted_at timestamptz,
  decided_by  uuid references people(id),
  decided_at  timestamptz,
  invoice     text,
  note        text,
  created_at  timestamptz not null default now()
);
select _org_table('expense_reports');
select _legal_hold_guard_on('expense_reports');
alter table expense_reports add primary key (org_id, id);
create policy expense_reports_staff on expense_reports for select to authenticated
  using ((select finance_staff()) or traveler = (select current_person_id()) or (select reports_to_me(traveler)));
grant usage on sequence expense_report_seq to k12_app;

create table expense_lines (
  report      text not null,
  line        int not null,
  kind        text not null check (kind in ('Mileage', 'Per diem', 'Lodging', 'Registration', 'Other')),
  on_date     date not null,
  quantity    numeric(10,2),             -- miles or days
  rate        numeric(10,4),             -- the district's rate when the line was entered
  amount      numeric(14,2) not null check (amount > 0),
  description text not null check (length(trim(description)) > 0)
);
select _org_table('expense_lines');
select _legal_hold_guard_on('expense_lines');
alter table expense_lines add primary key (org_id, report, line);
alter table expense_lines add foreign key (org_id, report) references expense_reports (org_id, id);
create policy expense_lines_staff on expense_lines for select to authenticated
  using (exists (select 1 from expense_reports r where r.id = report));

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.card.manage', 'Specialist', 'Accounts Payable: issue purchasing cards and import their statements'),
  ('finance.card.approve', 'Manager', 'Accounts Payable: approve a card statement someone else holds'),
  ('finance.travel.approve', 'Manager', 'Accounts Payable: approve travel and expense reports when the traveler''s supervisor does not')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, x.k, 'null'::jsonb, 'A district choice. The district enters its own rate and the source of it; this stack supplies no rate.',
       'Finance', x.l, x.d, 'number', 'cfo'
  from organizations o, (values
    ('travel_mileage_rate', 'Mileage rate, dollars a mile', 'Used for mileage lines on expense reports. Empty until the district sets it; mileage cannot be claimed until then.'),
    ('travel_per_diem_day', 'Meal per diem, dollars a day', 'Used for per-diem lines on expense reports. Empty until the district sets it; per diem cannot be claimed until then.')) x(k, l, d)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- The employee as a payee: one vendor record per person, made by finance when first needed.
create or replace function _employee_payee(p_person uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare v uuid; p people;
begin
  select id into v from records where kind = 'vendor' and data ->> 'person' = p_person::text;
  if v is not null then return v; end if;
  select * into p from people where id = p_person;
  insert into records (kind, key, name, data, owner_stack, created_by)
    values ('vendor', 'EMP-' || coalesce(nullif(p.employee_id, ''), left(p.id::text, 8)), p.full_name || ' (employee)',
            jsonb_build_object('person', p.id, 'employee', true), 'finance', current_person_id())
    returning id into v;
  return v;
end $$;

-- Who may not release a payment to this payee: whoever created the employee record, and the employee.
create or replace function _payee_creators(p_vendor uuid)
returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct x) filter (where x is not null), '{}') from (
    select (r.data ->> 'person')::uuid as x from records r where r.id = p_vendor and r.data ? 'person'
    union select h.created_by from records r join hr_employees h on h.person = (r.data ->> 'person')::uuid where r.id = p_vendor and r.data ? 'person') s
$$;

do $$ declare d text; begin
  d := pg_get_functiondef('release_payment_run'::regproc);
  if position('_payee_creators' in d) = 0 then
    d := replace(d, $x$    union select r.created_by) s;$x$,
                    $x$    union select r.created_by
    union select unnest(_payee_creators(iv.vendor)) from invoices iv where iv.run = p_run) s;$x$);
    if position('_payee_creators' in d) = 0 then raise exception 'release_payment_run did not take the employee rule'; end if;
    execute d;
  end if;
end $$;

-- A ready-to-pay invoice, approved by p_approver, posted like any approved invoice.
create or replace function _ready_invoice(p_vendor uuid, p_no text, p_date date, p_account uuid, p_amount numeric, p_note text, p_entered_by uuid, p_approver uuid)
returns text language plpgsql security definer set search_path = public as $$
declare iid text; ev bigint;
begin
  insert into invoices (vendor, invoice_no, invoice_date, received, amount, account, status, pay_amount, note, entered_by, approved_by)
    values (p_vendor, p_no, p_date, current_date, p_amount, p_account, 'Ready to pay', p_amount, p_note, p_entered_by, p_approver)
    returning id into iid;
  ev := _publish('finance.invoice.approved', jsonb_build_object('invoice', iid, 'amount', p_amount), null);
  update invoices set trace = ev where id = iid;
  return iid;
end $$;

-- ------------------------------------------------------------------ cards

create or replace function issue_purchasing_card(p_id text, p_holder uuid, p_last4 text, p_issuer_key text, p_limit numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid;
begin
  a := authorize('finance.card.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where kind = 'vendor' and key = p_issuer_key;
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s. Add the bank as a vendor first.', p_issuer_key)); end if;
  if coalesce(p_last4, '') !~ '^[0-9]{4}$' then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the last four digits of the card only. The full number is never stored.');
  end if;
  if not exists (select 1 from people where id = p_holder and active) then
    return jsonb_build_object('allowed', false, 'reason', 'The cardholder is not an active person. Choose the employee the card is issued to.');
  end if;
  insert into purchasing_cards (id, holder, last4, issuer, card_limit, created_by) values (trim(p_id), p_holder, p_last4, v, p_limit, current_person_id())
  on conflict (org_id, id) do update set holder = excluded.holder, last4 = excluded.last4, issuer = excluded.issuer, card_limit = excluded.card_limit, active = true;
  perform write_audit('finance.card.manage', 'Allowed', format('Card %s ending %s', trim(p_id), p_last4));
  return a || jsonb_build_object('id', trim(p_id));
end $$;

-- p_lines: [{"posted_on": "2026-11-03", "merchant": "Home Depot", "amount": 84.12, "description": "Hinges"}], from the CSV.
create or replace function import_card_statement(p_card text, p_period_end date, p_lines jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; sid text; x jsonb; n int := 0;
begin
  a := authorize('finance.card.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from purchasing_cards where id = p_card) then
    return jsonb_build_object('allowed', false, 'reason', format('There is no card %s. Issue the card first.', p_card));
  end if;
  if exists (select 1 from card_statements where card = p_card and period_end = p_period_end) then
    return jsonb_build_object('allowed', false, 'reason', format('Card %s already has a statement ending %s. Import each statement once.', p_card, p_period_end));
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The statement has no lines. Check the file has a date, merchant and amount on each row.');
  end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    if (x ->> 'posted_on') is null or coalesce(trim(x ->> 'merchant'), '') = '' or coalesce((x ->> 'amount')::numeric, 0) = 0 then
      return jsonb_build_object('allowed', false, 'reason', format('Row %s is missing its date, merchant or amount. Fix the file and import it again.', n + 1));
    end if;
    n := n + 1;
  end loop;
  insert into card_statements (card, period_end, imported_by) values (p_card, p_period_end, current_person_id()) returning id into sid;
  insert into card_lines (statement, line, posted_on, merchant, amount, description)
    select sid, o::int, (e ->> 'posted_on')::date, trim(e ->> 'merchant'), (e ->> 'amount')::numeric, nullif(trim(e ->> 'description'), '')
      from jsonb_array_elements(p_lines) with ordinality as t(e, o);
  perform write_audit('finance.card.manage', 'Allowed', format('%s imported for card %s: %s lines', sid, p_card, n));
  return a || jsonb_build_object('id', sid, 'lines', n);
end $$;

create or replace function code_card_line(p_statement text, p_line int, p_account_key text, p_purpose text, p_no_receipt text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s card_statements; c purchasing_cards; acct uuid; has_receipt boolean;
begin
  select * into s from card_statements where id = p_statement;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no statement %s. Check it on Purchasing cards.', p_statement)); end if;
  select * into c from purchasing_cards where id = s.card;
  if me is null or not (me = c.holder or finance_staff(me)) then
    return refuse('finance.card.code', 'Only the cardholder or Accounts Payable codes a card line. Ask the cardholder.', p_statement);
  end if;
  if s.status <> 'Imported' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is approved, so its lines no longer change. Ask Accounts Payable about a correction.', p_statement));
  end if;
  select id into acct from records where kind = 'account_code' and key = p_account_key;
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Choose an account from the chart.', p_account_key)); end if;
  if coalesce(trim(p_purpose), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say what the purchase was for. The approver and the auditor read it.');
  end if;
  has_receipt := exists (select 1 from documents d where d.links @> jsonb_build_array(jsonb_build_object('kind', 'card_line', 'id', p_statement || '-' || p_line)));
  if not has_receipt and coalesce(trim(p_no_receipt), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'There is no receipt on this line. Attach the receipt, or say why there is none.');
  end if;
  update card_lines set account = acct, purpose = trim(p_purpose), no_receipt = case when has_receipt then null else trim(p_no_receipt) end,
         coded_by = me, coded_at = now() where statement = p_statement and line = p_line;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s has no line %s. Check the line number.', p_statement, p_line)); end if;
  perform write_audit('finance.card.code', 'Allowed', format('%s line %s to %s', p_statement, p_line, p_account_key));
  return jsonb_build_object('allowed', true, 'statement', p_statement, 'line', p_line, 'receipt', has_receipt);
end $$;

create or replace function approve_card_statement(p_statement text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s card_statements; c purchasing_cards; g record; tot numeric; me uuid := current_person_id(); iid text; n int := 0;
begin
  select * into s from card_statements where id = p_statement for update;
  if not found or s.status <> 'Imported' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for approval. It may be approved already.', p_statement));
  end if;
  select * into c from purchasing_cards where id = s.card;
  select coalesce(sum(amount), 0) into tot from card_lines where statement = s.id;
  a := authorize('finance.card.approve', dept_for('accounts_payable'), tot, array[c.holder]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if exists (select 1 from card_lines where statement = s.id and account is null) then
    return jsonb_build_object('allowed', false, 'reason', format('%s has lines nobody has coded. The cardholder codes each one, with its receipt.', p_statement));
  end if;
  -- One invoice to the bank per account: a refund on the statement nets against the purchases on the same account.
  if exists (select 1 from card_lines where statement = s.id group by account having sum(amount) <= 0) then
    return jsonb_build_object('allowed', false, 'reason', format('%s has an account whose credits are as large as its purchases. Accounts Payable records that refund separately; recode it first.', p_statement));
  end if;
  for g in select cl.account, sum(cl.amount) as amt, max(cl.posted_on) as last_on, string_agg(cl.merchant, ', ' order by cl.line) as who
             from card_lines cl where cl.statement = s.id group by cl.account loop
    iid := _ready_invoice(c.issuer, format('%s-%s', s.id, (select key from records where id = g.account)), g.last_on, g.account, g.amt,
                          format('Card %s ending %s: %s', c.id, c.last4, left(g.who, 200)), c.holder, me);
    update card_lines set invoice = iid where statement = s.id and account = g.account;
    n := n + 1;
  end loop;
  update card_statements set status = 'Approved', approved_by = me, approved_at = now() where id = s.id;
  perform _seal_papers('card_statement', s.id, 'approved', me);
  perform write_audit('finance.card.approve', 'Allowed', format('%s approved: %s lines, %s', s.id, n, tot));
  return a || jsonb_build_object('id', s.id, 'invoices', n, 'total', tot);
end $$;

-- ------------------------------------------------------------------ travel

create or replace function _may_approve_travel(p_traveler uuid, p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in. Sign in and try again.'); end if;
  if me = p_traveler then
    return refuse('finance.travel.approve', 'No one approves their own travel. Your supervisor or Accounts Payable approves it.', p_traveler::text);
  end if;
  if reports_to(p_traveler, me) then
    perform write_audit('finance.travel.approve', 'Allowed', 'Supervisor of the traveler');
    return jsonb_build_object('allowed', true, 'as', 'supervisor');
  end if;
  return authorize('finance.travel.approve', dept_for('accounts_payable'), p_amount, array[p_traveler]);
end $$;

create or replace function request_travel(p_purpose text, p_destination text, p_starts date, p_ends date, p_estimate numeric, p_account_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); acct uuid; tid text;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('finance.travel.request', 'Only district staff request travel. Sign in with your staff account.', p_purpose);
  end if;
  select id into acct from records where kind = 'account_code' and key = p_account_key;
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Choose the account that pays for the trip.', p_account_key)); end if;
  if coalesce(trim(p_purpose), '') = '' or coalesce(trim(p_destination), '') = '' or p_starts is null or p_ends is null or p_ends < p_starts or coalesce(p_estimate, -1) < 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A trip needs its purpose, destination, dates in order, and an estimate. Fill in each one.');
  end if;
  insert into travel_requests (traveler, purpose, destination, starts, ends, estimate, account)
    values (me, trim(p_purpose), trim(p_destination), p_starts, p_ends, p_estimate, acct) returning id into tid;
  perform write_audit('finance.travel.request', 'Allowed', format('%s: %s to %s', tid, trim(p_purpose), trim(p_destination)));
  return jsonb_build_object('allowed', true, 'id', tid);
end $$;

create or replace function decide_travel(p_id text, p_approve boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare t travel_requests; a jsonb;
begin
  select * into t from travel_requests where id = p_id for update;
  if not found or t.status <> 'Requested' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for a decision. It was decided already.', p_id));
  end if;
  a := _may_approve_travel(t.traveler, t.estimate);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not p_approve and coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A denial needs a reason. Say why, so the traveler knows.');
  end if;
  update travel_requests set status = case when p_approve then 'Approved' else 'Denied' end, decided_by = current_person_id(), decided_at = now(),
         note = nullif(trim(p_note), '') where id = p_id;
  return a || jsonb_build_object('id', p_id, 'status', case when p_approve then 'Approved' else 'Denied' end);
end $$;

create or replace function start_expense_report(p_travel text default null, p_account_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t travel_requests; acct uuid; rid text;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('finance.travel.request', 'Only district staff file expense reports. Sign in with your staff account.', p_travel);
  end if;
  if p_travel is not null then
    select * into t from travel_requests where id = p_travel;
    if not found or t.traveler <> me or t.status <> 'Approved' then
      return jsonb_build_object('allowed', false, 'reason', format('%s is not an approved trip of yours. Choose one of your approved trips.', p_travel));
    end if;
    acct := t.account;
  else
    select id into acct from records where kind = 'account_code' and key = p_account_key;
  end if;
  if acct is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the account that pays for it. Use the trip''s, or pick one.'); end if;
  insert into expense_reports (traveler, travel, account) values (me, p_travel, acct) returning id into rid;
  return jsonb_build_object('allowed', true, 'id', rid);
end $$;

create or replace function add_expense_line(p_report text, p_kind text, p_on date, p_quantity numeric, p_amount numeric, p_description text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r expense_reports; rate numeric; amt numeric; n int;
begin
  select * into r from expense_reports where id = p_report;
  if not found or r.traveler <> coalesce(me, '00000000-0000-0000-0000-000000000000') then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not one of your expense reports. Open your own report.', p_report));
  end if;
  if r.status not in ('Draft', 'Returned') then
    return jsonb_build_object('allowed', false, 'reason', format('%s has been submitted. Ask for it back to change it.', p_report));
  end if;
  if p_kind not in ('Mileage', 'Per diem', 'Lodging', 'Registration', 'Other') or p_on is null or coalesce(trim(p_description), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A line needs its kind, date and a description. Fill in each one.');
  end if;
  if p_kind in ('Mileage', 'Per diem') then
    rate := _setting_num(case p_kind when 'Mileage' then 'travel_mileage_rate' else 'travel_per_diem_day' end);
    if rate is null then
      return jsonb_build_object('allowed', false, 'reason', format('The district has not set its %s rate. Finance sets it in Settings before it can be claimed.', lower(p_kind)));
    end if;
    if coalesce(p_quantity, 0) <= 0 then
      return jsonb_build_object('allowed', false, 'reason', format('Enter the %s.', case p_kind when 'Mileage' then 'miles driven' else 'number of days' end) || ' The amount is worked out from the district''s rate.');
    end if;
    amt := round(p_quantity * rate, 2);
  else
    amt := p_amount;
    if coalesce(amt, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter what it cost. Attach the receipt to the report.'); end if;
  end if;
  select coalesce(max(line), 0) + 1 into n from expense_lines where report = p_report;
  insert into expense_lines (report, line, kind, on_date, quantity, rate, amount, description)
    values (p_report, n, p_kind, p_on, case when rate is not null then p_quantity end, rate, amt, trim(p_description));
  return jsonb_build_object('allowed', true, 'report', p_report, 'line', n, 'amount', amt);
end $$;

create or replace function submit_expense_report(p_report text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r expense_reports;
begin
  select * into r from expense_reports where id = p_report for update;
  if not found or r.traveler <> coalesce(current_person_id(), '00000000-0000-0000-0000-000000000000') or r.status not in ('Draft', 'Returned') then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not a draft of yours. Open your own report.', p_report));
  end if;
  if not exists (select 1 from expense_lines where report = p_report) then
    return jsonb_build_object('allowed', false, 'reason', 'The report has no lines. Add what you spent first.');
  end if;
  update expense_reports set status = 'Submitted', submitted_at = now() where id = p_report;
  return jsonb_build_object('allowed', true, 'id', p_report, 'total', (select sum(amount) from expense_lines where report = p_report));
end $$;

create or replace function decide_expense_report(p_report text, p_approve boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r expense_reports; a jsonb; tot numeric; iid text;
begin
  select * into r from expense_reports where id = p_report for update;
  if not found or r.status <> 'Submitted' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for approval. It may be a draft or decided already.', p_report));
  end if;
  select sum(amount) into tot from expense_lines where report = p_report;
  a := _may_approve_travel(r.traveler, tot);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not p_approve then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A return needs a reason. Say what to fix.'); end if;
    update expense_reports set status = 'Returned', decided_by = current_person_id(), decided_at = now(), note = trim(p_note) where id = p_report;
    return a || jsonb_build_object('id', p_report, 'status', 'Returned');
  end if;
  iid := _ready_invoice(_employee_payee(r.traveler), r.id, current_date, r.account, tot,
                        format('Reimbursement, %s', coalesce((select purpose from travel_requests where id = r.travel), 'expense report')), r.traveler, current_person_id());
  update expense_reports set status = 'Approved', decided_by = current_person_id(), decided_at = now(), invoice = iid, note = nullif(trim(p_note), '') where id = p_report;
  perform _seal_papers('expense_report', r.id, 'approved', current_person_id());
  return a || jsonb_build_object('id', p_report, 'status', 'Approved', 'invoice', iid, 'total', tot);
end $$;

select _hand_functions_to_app();
