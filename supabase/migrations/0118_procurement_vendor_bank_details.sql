-- 0118 BF-10a: a vendor's bank details, entered by one person and verified by another, and printable checks.
--
-- A changed bank account is the most common way a district is defrauded: an email, apparently from a vendor, asks
-- the district to send future payments to a new account. So:
--   * Purchasing enters a vendor's bank details (bank name, account type, last four digits). Entering them puts the
--     vendor on payment hold and announces procurement.vendor.bank_changed.
--   * A second person in Purchasing, a Manager or above, who neither entered the details nor created the vendor,
--     verifies them and says how the vendor confirmed them. That clears the hold.
--   * A payment run is not released while it pays a vendor on hold, or pays by ACH a vendor with no verified
--     details. The refusal names the vendor.
--   * Each ACH payment records which verified details it went to. Entering new details supersedes the old ones;
--     nothing is deleted.
--
-- The whole account and routing numbers are never stored, as in 0093 and 0117: the last four digits only, checked at
-- the table. That is also why a check printed here has no MICR line: the routing and account numbers that line
-- carries are not in the system. The district's check printer or bank adds it.
--
-- Bank file export (NACHA, positive pay) is BF-10b. It waits for the bank's file specification (V-19 in the source
-- pack), which is not in docs/knowledge-base/business-finance-sources/; see docs/backlog.md.
--
-- No law is cited for the two-person rule. It is the district's own internal control (SOURCES.ownwork).
-- Retention: no Schedule GR series was chosen for vendor bank details in this migration: UNVERIFIED -- LEGAL REVIEW
-- REQUIRED. Legal-hold guard on.

-- ---------------------------------------------------------------- 1. the hold, on the vendor's profile

alter table vendor_profiles add column if not exists payment_hold text;
alter table vendor_profiles add column if not exists payment_hold_at timestamptz;
comment on column vendor_profiles.payment_hold is 'Why payments to this vendor are held. Set when bank details change; cleared when a second person verifies them.';

-- ---------------------------------------------------------------- 2. the details

create sequence if not exists vbd_seq start 1;

create table vendor_bank_details (
  id            text primary key default 'VBD-' || nextval('vbd_seq'),
  vendor        uuid not null references records(id),
  bank_name     text not null,
  account_type  text not null check (account_type in ('checking', 'savings')),
  last4         text not null check (last4 ~ '^[0-9]{4}$'),
  status        text not null default 'Entered' check (status in ('Entered', 'Verified', 'Superseded')),
  note          text,
  entered_by    uuid references people(id),
  entered_at    timestamptz not null default now(),
  verified_by   uuid references people(id),
  verified_at   timestamptz,
  how_confirmed text,
  superseded_at timestamptz
);
select _org_table('vendor_bank_details');
select _legal_hold_guard_on('vendor_bank_details');
alter table vendor_bank_details drop constraint vendor_bank_details_pkey;
alter table vendor_bank_details add primary key (org_id, id);
-- One set of current details per vendor.
create unique index vendor_bank_details_current on vendor_bank_details (org_id, vendor) where status <> 'Superseded';
create policy vendor_bank_details_staff on vendor_bank_details for select to authenticated using ((select finance_staff()));
comment on column vendor_bank_details.last4 is 'The last four digits of the account only. The whole account and routing numbers are deliberately not stored anywhere in this system.';

-- Nothing longer than four digits gets in by the note or the confirmation either, whoever writes the row.
create or replace function _vendor_bank_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if coalesce(new.note, '') ~ '\d{6,}' or coalesce(new.how_confirmed, '') ~ '\d{6,}' or coalesce(new.bank_name, '') ~ '\d{6,}' then
    raise exception 'That looks like an account or routing number. The whole numbers are deliberately not stored anywhere in this system; keep the last four digits in their own field.'
      using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger vendor_bank_guard before insert or update on vendor_bank_details for each row execute function _vendor_bank_guard();

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o,
  (values ('procurement.vendor.bank.enter', 'Specialist', 'Purchasing: enter a vendor''s bank details (puts the vendor on payment hold)'),
          ('procurement.vendor.bank.verify', 'Manager', 'Purchasing: verify a vendor''s bank details with the vendor (clears the hold)')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- ---------------------------------------------------------------- 3. entering and verifying

create or replace function enter_vendor_bank_details(p_vendor_key text, p_bank_name text, p_account_type text, p_last4 text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid; l4 text := regexp_replace(coalesce(p_last4, ''), '\s', '', 'g'); vid text; ev bigint;
begin
  a := authorize('procurement.vendor.bank.enter', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s.', p_vendor_key)); end if;
  if l4 !~ '^[0-9]{4}$' then
    return refuse('procurement.vendor.bank.enter',
      'Enter the last four digits of the account only. The whole account and routing numbers are deliberately not stored anywhere in this system.', p_vendor_key);
  end if;
  if coalesce(p_note, '') ~ '\d{6,}' or coalesce(p_bank_name, '') ~ '\d{6,}' then
    return refuse('procurement.vendor.bank.enter',
      'That looks like an account or routing number. The whole numbers are deliberately not stored anywhere in this system.', p_vendor_key);
  end if;
  if coalesce(trim(p_bank_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say which bank.'); end if;
  if coalesce(p_account_type, '') not in ('checking', 'savings') then
    return jsonb_build_object('allowed', false, 'reason', 'An account is checking or savings.');
  end if;

  update vendor_bank_details set status = 'Superseded', superseded_at = now() where vendor = v and status <> 'Superseded';
  insert into vendor_bank_details (vendor, bank_name, account_type, last4, note, entered_by)
    values (v, trim(p_bank_name), p_account_type, l4, nullif(trim(p_note), ''), current_person_id()) returning id into vid;
  insert into vendor_profiles (vendor) values (v) on conflict (vendor) do nothing;
  update vendor_profiles set payment_hold = 'Bank details changed and not yet verified by a second person.', payment_hold_at = now() where vendor = v;
  ev := _publish('procurement.vendor.bank_changed', jsonb_build_object('vendor', p_vendor_key, 'details', vid, 'last4', l4), null);
  perform write_audit('procurement.vendor.bank.enter', 'Allowed', format('%s bank details entered: %s %s ending %s; payments held', p_vendor_key, trim(p_bank_name), p_account_type, l4));
  return a || jsonb_build_object('vendor', p_vendor_key, 'id', vid, 'held', true, 'event', ev);
end $$;

-- A second person confirms with the vendor, by phone, using a number already on file. Whoever entered the details
-- cannot, and nor can whoever created the vendor.
create or replace function verify_vendor_bank_details(p_vendor_key text, p_how_confirmed text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; d vendor_bank_details; maker uuid;
begin
  select x.* into d from vendor_bank_details x join records r on r.id = x.vendor
   where r.kind = 'vendor' and r.key = p_vendor_key and x.status <> 'Superseded';
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s has no bank details on record.', p_vendor_key)); end if;
  select created_by into maker from records where id = d.vendor;
  a := authorize('procurement.vendor.bank.verify', dept_for('purchasing'), null, array_remove(array[d.entered_by, maker], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status = 'Verified' then return jsonb_build_object('allowed', false, 'reason', format('%s''s bank details are already verified.', p_vendor_key)); end if;
  if coalesce(trim(p_how_confirmed), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say how the vendor confirmed the details: who you spoke to, and the number you called from the vendor file.');
  end if;
  if p_how_confirmed ~ '\d{6,}' and p_how_confirmed !~ '\d{3}-\d{3}-\d{4}' then
    return refuse('procurement.vendor.bank.verify',
      'That looks like an account or routing number. The whole numbers are deliberately not stored anywhere in this system.', p_vendor_key);
  end if;
  update vendor_bank_details set status = 'Verified', verified_by = current_person_id(), verified_at = now(), how_confirmed = trim(p_how_confirmed)
   where org_id = d.org_id and id = d.id;
  update vendor_profiles set payment_hold = null, payment_hold_at = null where vendor = d.vendor;
  perform write_audit('procurement.vendor.bank.verify', 'Allowed', format('%s bank details ending %s verified: %s', p_vendor_key, d.last4, trim(p_how_confirmed)));
  return a || jsonb_build_object('vendor', p_vendor_key, 'id', d.id, 'verified', true);
end $$;

-- Who in a run cannot be paid yet, and why. Empty when the run can go.
create or replace function payment_run_bank_holds(p_run text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('vendor', v.key, 'name', v.name, 'why', w.why) order by v.name), '[]'::jsonb)
    from (select distinct vendor from invoices where run = p_run) i
    join records v on v.id = i.vendor
    left join vendor_profiles vp on vp.vendor = i.vendor
    cross join lateral (select case
        when vp.payment_hold is not null then format('payments are held: %s', rtrim(lower(left(vp.payment_hold, 1)) || substr(vp.payment_hold, 2), '.'))
        when coalesce(vp.payment_method, 'check') = 'ach'
             and not exists (select 1 from vendor_bank_details b where b.vendor = i.vendor and b.status = 'Verified')
          then 'it is paid by ACH and has no verified bank details'
      end as why) w
   where w.why is not null and finance_staff()
$$;

-- ---------------------------------------------------------------- 4. release refuses a held vendor

do $$ declare d text; begin
  d := pg_get_functiondef('release_payment_run(text)'::regprocedure);
  if position('payment_run_bank_holds' in d) = 0 then
    d := replace(d, $x$  if not (a ->> 'allowed')::boolean then return a; end if;
$x$, $x$  if not (a ->> 'allowed')::boolean then return a; end if;

  -- 0118: a changed bank account is not paid until a second person has verified it.
  declare banks jsonb := payment_run_bank_holds(p_run);
  begin
    if jsonb_array_length(banks) > 0 then
      return refuse('finance.payment.release', format('%s is held: %s. A second person in Purchasing verifies bank details with the vendor before the district pays into them.',
        p_run, (select string_agg(format('%s %s', x ->> 'name', x ->> 'why'), '; ') from jsonb_array_elements(banks) x)), p_run);
    end if;
  end;
$x$);
    if position('payment_run_bank_holds' in d) = 0 then raise exception '0118 could not extend release_payment_run'; end if;
    execute d;
  end if;
end $$;

-- ---------------------------------------------------------------- 5. each ACH payment says where it went

alter table payments add column if not exists vendor_bank_detail text;

create or replace function _payment_bank_detail() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.method = 'ach' and new.vendor_bank_detail is null then
    new.vendor_bank_detail := (select id from vendor_bank_details where org_id = new.org_id and vendor = new.vendor and status = 'Verified');
  end if;
  return new;
end $$;
create trigger payments_bank_detail before insert on payments for each row execute function _payment_bank_detail();

-- ---------------------------------------------------------------- 6. a printable check

create or replace function amount_in_words(p_amount numeric) returns text
language plpgsql immutable set search_path = public as $$
declare
  ones text[] := array['one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen',
                       'fourteen','fifteen','sixteen','seventeen','eighteen','nineteen'];
  tens text[] := array['','twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety'];
  scales text[] := array['', ' thousand', ' million', ' billion'];
  whole bigint := floor(abs(p_amount)); cents int := round((abs(p_amount) - floor(abs(p_amount))) * 100);
  out_ text := ''; g int; part text; i int := 1; h int; r int;
begin
  if p_amount is null then return null; end if;
  if cents = 100 then whole := whole + 1; cents := 0; end if;
  if whole = 0 then out_ := 'zero'; end if;
  while whole > 0 loop
    g := whole % 1000; whole := whole / 1000;
    if g > 0 then
      h := g / 100; r := g % 100; part := '';
      if h > 0 then part := ones[h] || ' hundred'; end if;
      if r > 0 then
        part := part || case when h > 0 then ' ' else '' end ||
                case when r < 20 then ones[r] else tens[r / 10] || case when r % 10 > 0 then '-' || ones[r % 10] else '' end end;
      end if;
      out_ := trim(part || scales[i] || ' ' || out_);
    end if;
    i := i + 1;
  end loop;
  out_ := upper(left(out_, 1)) || substr(out_, 2);
  return out_ || ' and ' || lpad(cents::text, 2, '0') || '/100 dollars';
end $$;

-- What goes on a check: payee, amount in figures and words, number, date, and the invoice it pays. No signature and
-- no MICR line: the district's check stock, printer or bank supplies those, because the routing and account numbers
-- are not in the system.
create or replace function check_for(p_payment text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('payment', p.id, 'number', p.number::text, 'date', p.paid_on, 'amount', p.amount,
           'amount_words', amount_in_words(p.amount), 'payee', v.name, 'vendor_key', v.key,
           'memo', format('Invoice %s dated %s', i.invoice_no, to_char(i.invoice_date, 'FMMM/FMDD/YYYY')),
           'district', (select name from organizations where id = current_org()),
           'bank', (select name from records where id = p.bank_account), 'status', p.status)
    from payments p join invoices i on i.id = p.invoice join records v on v.id = p.vendor
   where p.id = p_payment and p.method = 'check' and finance_staff()
$$;

-- ---------------------------------------------------------------- 7. bulk load: loaded details are unverified, so they hold payment

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''vendor_bank_details''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'vendor_bank_details' then
    perform _ok(enter_vendor_bank_details(_cell(r,'vendor'), _cell(r,'bank'), coalesce(nullif(lower(_cell(r,'account_type')), ''), 'checking'),
      _cell(r,'last4'), _cell(r,'note')));
    return 'Entered bank details for ' || _cell(r,'vendor') || '; held until verified';
  when 'account_codes' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('vendor_bank_details', 'Vendor bank details', 'One row per vendor paid by ACH: the bank, the account type and the last four digits of the account. Every loaded row puts the vendor on payment hold until a second person in Purchasing verifies it with the vendor. Never put a whole account or routing number in this file.', 'Purchasing (Specialist and above)', '[{"name": "vendor", "required": true, "type": "text", "help": "The vendor''s number.", "example": "V-COASTAL"}, {"name": "bank", "required": true, "type": "text", "help": "The bank''s name.", "example": "Gulf Coast State Bank"}, {"name": "account_type", "required": false, "type": "text", "help": "checking or savings. Defaults to checking.", "example": "checking"}, {"name": "last4", "required": true, "type": "text", "help": "The last four digits of the account only.", "example": "7731"}, {"name": "note", "required": false, "type": "text", "help": "", "example": "From the vendor''s ACH form"}]'::jsonb, 40)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
