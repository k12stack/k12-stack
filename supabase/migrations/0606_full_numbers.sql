-- 0606: full Social Security, tax ID and bank numbers for staff and vendors, locked.
-- Work order: docs/work-orders/2026-12-23-erp-office-speed.md. Design and the reviewer's list: docs/design/full-numbers.md.
-- The owner chose this on Dec 23, 2026, for staff and vendors only. Never a student's or a family's.
--
-- OFF FOR REAL DISTRICTS. _real_numbers_open() answers false. Only a new migration can change it, after counsel and an
-- outside security review. Demo and practice districts take made-up numbers only: ones that no one can ever be issued.
--
-- What holds it:
--  * One table, no reader. No policy lets a signed-in person select from it, and no function hands a number back.
--    To check a number, type it and be told whether it matches.
--  * Each row is sealed with AES-256 under a key of its own (vault secret k12_numbers_key), different for each district,
--    and says inside the seal whose it is, so a row moved to someone else will not open.
--  * Entering one for someone else, checking one and making a file each need a fresh second sign-in step.
--  * A second person verifies a number before money follows it. The one it replaces is wiped then.
--  * A refusal, an audit line and an error never repeat what was typed.

create function _real_numbers_open() returns boolean language sql immutable set search_path = public as $$ select false $$;
comment on function _real_numbers_open() is 'The lock on real numbers, for every district at once. Change it only by a migration, after counsel and an outside security review (docs/design/full-numbers.md).';

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'full_numbers', 'false'::jsonb, 'A district choice, after its own counsel agrees. UNVERIFIED — LEGAL REVIEW REQUIRED.', 'Payroll', 'Keep full numbers for bank and tax files',
       'Lets Payroll and Purchasing keep full Social Security, tax ID and bank numbers, sealed, to make deposit, W-2, 1099 and TRS files. K12 Stack keeps this off for every real district until counsel and an outside security review are done.', 'boolean', 'cfo'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'full_numbers');

-- off: nothing is kept. made-up: a demo or practice district. real: a district, once both locks are open.
create function _numbers_mode() returns text language sql stable security definer set search_path = public as $$
  select case when o.kind in ('demo', 'sandbox') then 'made-up'
              when _real_numbers_open() and coalesce((_setting('full_numbers') #>> '{}')::boolean, false) then 'real' else 'off' end
    from organizations o where o.id = current_org()
$$;

create function _numbers_key() returns text language plpgsql stable security definer set search_path = public as $$
declare k text := nullif(current_setting('k12.numbers_key', true), ''); who text;
begin
  if current_org() is null then raise exception 'numbers_key_missing' using hint = 'No district is selected.'; end if;
  if k is null then
    begin execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_numbers_key'' limit 1' into k;
    exception when others then k := null; end;
  end if;
  if k is null or length(k) < 32 then raise exception 'numbers_key_missing' using hint = 'The key for full numbers is not set (vault secret k12_numbers_key, 32 characters or more).'; end if;
  -- a practice district is a copy of the demo, so its sealed rows must open there too
  select case when o.kind in ('demo', 'sandbox') then 'made-up' else o.id::text end into who from organizations o where o.id = current_org();
  return encode(extensions.hmac('numbers/' || coalesce(who, current_org()::text), k, 'sha256'), 'hex');
end $$;

create function _numbers_ready() returns boolean language plpgsql stable security definer set search_path = public as $$
begin perform _numbers_key(); return true; exception when others then return false; end $$;

create table locked_numbers (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  person uuid references people(id) on delete cascade,
  vendor uuid references records(id) on delete cascade,
  kind text not null check (kind in ('tax', 'bank', 'facts')),
  cipher bytea,
  tag text,
  last4 text check (last4 ~ '^[0-9]{4}$'),
  tin_type text check (tin_type in ('ssn', 'ein', 'itin')),
  bank_name text, account_type text check (account_type in ('checking', 'savings')),
  effective date not null default current_date,
  status text not null default 'Entered' check (status in ('Entered', 'Verified', 'Replaced', 'Erased')),
  vendor_detail text,
  entered_by uuid references people(id), entered_at timestamptz not null default now(),
  verified_by uuid references people(id), verified_at timestamptz, how_confirmed text,
  prenoted_at timestamptz, ended_at timestamptz,
  check ((person is null) <> (vendor is null)),
  check (status in ('Replaced', 'Erased') or cipher is not null));
comment on table locked_numbers is 'Sealed Social Security, tax ID and bank numbers of staff and vendors (0606). No signed-in person can read it. cipher is wiped when a number is replaced or erased.';
create unique index locked_numbers_person on locked_numbers (org_id, person, kind, status) where person is not null and status in ('Entered', 'Verified');
create unique index locked_numbers_vendor on locked_numbers (org_id, vendor, kind, status) where vendor is not null and status in ('Entered', 'Verified');
create index locked_numbers_tag on locked_numbers (org_id, kind, tag) where status in ('Entered', 'Verified');
select _org_table('locked_numbers');
revoke all on locked_numbers from authenticated, anon;
create trigger legal_hold_guard before delete on locked_numbers for each row execute function _legal_hold_guard();

-- How often someone typed a number to check it and was wrong: five misses in an hour closes checking for them.
create table number_checks (
  id bigserial primary key, org_id uuid not null default current_org() references organizations(id) on delete cascade,
  who uuid references people(id), matched boolean not null, at timestamptz not null default now());
create index number_checks_who on number_checks (org_id, who, at desc);
select _org_table('number_checks');
revoke all on number_checks from authenticated, anon;
create trigger legal_hold_guard before delete on number_checks for each row execute function _legal_hold_guard();

create function _digits(p text) returns text language sql immutable set search_path = public as $$ select regexp_replace(coalesce(p, ''), '\D', '', 'g') $$;

-- The routing number's own check digit: 3, 7 and 1 over the nine digits come to a multiple of ten.
create function _routing_ok(p text) returns boolean language sql immutable set search_path = public as $$
  select p ~ '^[0-9]{9}$' and (select sum(substr(p, i, 1)::int * (array[3, 7, 1])[(i - 1) % 3 + 1]) from generate_series(1, 9) i) % 10 = 0
$$;

-- What is wrong with a number, or nothing. The answer never holds the number.
create function _number_problem(p_mode text, p_kind text, p_type text, p jsonb) returns text language plpgsql immutable set search_path = public as $$
declare n text := p ->> 'number'; r text := p ->> 'routing'; a text := p ->> 'account'; area int;
begin
  if p_kind = 'tax' then
    if n !~ '^[0-9]{9}$' then return 'That number does not have nine digits. Type all nine, with or without dashes.'; end if;
    if n ~ '^(\d)\1{8}$' or n in ('123456789', '078051120') then return 'That number is a well-known example, not a real or a practice one. Type it again from the form.'; end if;
    area := left(n, 3)::int;
    if p_mode = 'made-up' then
      if p_type = 'ein' and left(n, 2) <> '00' then return 'This is a practice district, so it takes made-up numbers only. Use an EIN that starts with 00, which the IRS never gives out.'; end if;
      if p_type <> 'ein' and area not in (0, 666) then return 'This is a practice district, so it takes made-up numbers only. Use a number that starts with 666, which Social Security never gives out.'; end if;
      return null;
    end if;
    if p_type = 'ssn' and (area in (0, 666) or area >= 900 or substr(n, 4, 2) = '00' or right(n, 4) = '0000') then return 'Social Security never gives out a number like that one. Check it against the card.'; end if;
    if p_type = 'itin' and area < 900 then return 'An ITIN starts with 9. Check the W-9, or choose Social Security or EIN.'; end if;
    if p_type = 'ein' and left(n, 2) in ('00', '07', '08', '09', '17', '18', '19', '28', '29', '49', '69', '70', '78', '79', '89') then return 'No EIN starts with those two digits. Check it against the W-9.'; end if;
  elsif p_kind = 'bank' then
    if not _routing_ok(coalesce(r, '')) then return 'That routing number does not check out. It is the nine digits at the bottom left of a check; one of them is probably mistyped.'; end if;
    if p_mode = 'made-up' and left(r, 2) not between '90' and '99' then return 'This is a practice district, so it takes made-up numbers only. Use a routing number that starts with 99, like 990000013, which no bank has.'; end if;
    if p_mode = 'real' and not (left(r, 2)::int between 1 and 12 or left(r, 2)::int between 21 and 32) then return 'That routing number is not one a bank account uses. Ask the bank for its ACH routing number.'; end if;
    if coalesce(a, '') !~ '^[0-9]{4,17}$' then return 'An account number has 4 to 17 digits. Type it without the check number after it.'; end if;
    if a = r then return 'The account number is the same as the routing number. Type the account number, which comes after it on a check.'; end if;
  end if;
  return null;
end $$;

-- Clean what was typed. facts: the legal name, address and birth date a W-2 and TRS ask for.
create function _number_clean(p_kind text, p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select case p_kind
    when 'tax' then jsonb_build_object('number', _digits(p ->> 'number'))
    when 'bank' then jsonb_build_object('routing', _digits(p ->> 'routing'), 'account', regexp_replace(coalesce(p ->> 'account', ''), '[\s-]', '', 'g'))
    else (select coalesce(jsonb_object_agg(k, nullif(trim(p ->> k), '')), '{}') from unnest(array['first', 'middle', 'last', 'suffix', 'street', 'street2', 'city', 'state', 'zip', 'born', 'sex']) k) end
$$;

create function _facts_problem(p jsonb) returns text language plpgsql stable set search_path = public as $$
declare born date;
begin
  if p ->> 'first' is null or p ->> 'last' is null then return 'The legal name needs a first and a last name. Type them as they are on the Social Security card.'; end if;
  if p ->> 'street' is null or p ->> 'city' is null or coalesce(p ->> 'state', '') !~ '^[A-Za-z]{2}$' or coalesce(p ->> 'zip', '') !~ '^[0-9]{5}(-?[0-9]{4})?$' then
    return 'The address is not complete. It needs a street, a city, a two-letter state and a ZIP code.'; end if;
  if p ->> 'born' is not null then
    begin born := (p ->> 'born')::date; exception when others then return 'That birth date is not a date. Use the date picker, or type it as year, month and day.'; end;
    if born > current_date - interval '14 years' or born < date '1900-01-01' then return 'That birth date can''t be right for an employee. Check the year.'; end if;
  end if;
  if coalesce(p ->> 'sex', 'F') not in ('M', 'F') then return 'TRS takes M or F there, as its own record has it. Leave it empty if the person is not in TRS.'; end if;
  return null;
end $$;

-- Seal and open. The key is already 256 random bits, so the seal does not stretch it, and 8,000 open in seconds.
create function _seal(p_owner uuid, p jsonb) returns bytea language sql volatile security definer set search_path = public as $$
  select extensions.pgp_sym_encrypt(jsonb_build_object('o', p_owner, 'd', p)::text, _numbers_key(), 'cipher-algo=aes256, s2k-mode=1, s2k-digest-algo=sha256, compress-algo=0')
$$;
create function _open_numbers(p_kind text, p_side text, p_owners uuid[]) returns table (owner uuid, d jsonb, last4 text, account_type text, tin_type text, status text, id bigint)
language plpgsql stable security definer set search_path = public as $$
declare k text := _numbers_key(); loose boolean := _numbers_mode() = 'made-up'; r record; x jsonb;
begin
  for r in select distinct on (coalesce(n.person, n.vendor)) n.* from locked_numbers n
            where n.kind = p_kind and n.status in ('Entered', 'Verified') and case when p_side = 'person' then n.person = any (p_owners) else n.vendor = any (p_owners) end
            order by coalesce(n.person, n.vendor), (n.status = 'Verified') desc loop
    x := extensions.pgp_sym_decrypt(r.cipher, k)::jsonb;
    if not loose and (x ->> 'o')::uuid is distinct from coalesce(r.person, r.vendor) then raise exception 'numbers_moved' using hint = 'A sealed number is on the wrong record. Nothing was made; tell whoever looks after security.'; end if;
    owner := coalesce(r.person, r.vendor); d := x -> 'd'; last4 := r.last4; account_type := r.account_type; tin_type := r.tin_type; status := r.status; id := r.id;
    return next;
  end loop;
end $$;

create function _number_tag(p_kind text, p jsonb) returns text language sql stable security definer set search_path = public as $$
  select case when p_kind = 'facts' then null else encode(extensions.hmac(p_kind || '/' || coalesce(p ->> 'number', (p ->> 'routing') || '/' || (p ->> 'account')), _numbers_key(), 'sha256'), 'hex') end
$$;

-- Why numbers can't be kept or used just now, or nothing.
create function _numbers_stop() returns text language plpgsql stable security definer set search_path = public as $$
begin
  if _numbers_mode() = 'off' then return 'Full numbers are off for this district. K12 Stack keeps them off until counsel and an outside security review are done, so keep only the last four digits.'; end if;
  if not _numbers_ready() then return 'The key that seals full numbers is not set up. Whoever runs the server sets it; nothing was saved.'; end if;
  return null;
end $$;

-- Wipe what is inside, keep the line that says it was there. A legal hold keeps it sealed instead.
create function _wipe_number(p_id bigint, p_status text) returns void language plpgsql security definer set search_path = public as $$
declare r locked_numbers;
begin
  select * into r from locked_numbers where id = p_id;
  update locked_numbers set status = p_status, ended_at = now(), tag = null,
         cipher = case when cardinality(_holds_on('locked_numbers', coalesce(r.person, r.vendor)::text, to_jsonb(r) - 'cipher')) > 0 then cipher end
   where id = p_id;
end $$;

create function _keep_number(p_side text, p_owner uuid, p_kind text, p_type text, p_clean jsonb, p_extra jsonb) returns bigint language plpgsql security definer set search_path = public as $$
declare n bigint; old bigint;
begin
  select id into old from locked_numbers where kind = p_kind and status = 'Entered' and case when p_side = 'person' then person = p_owner else vendor = p_owner end;
  if old is not null then perform _wipe_number(old, 'Replaced'); end if;
  insert into locked_numbers (person, vendor, kind, cipher, tag, last4, tin_type, bank_name, account_type, effective, vendor_detail, entered_by)
    values (case when p_side = 'person' then p_owner end, case when p_side = 'vendor' then p_owner end, p_kind, _seal(p_owner, p_clean), _number_tag(p_kind, p_clean),
            right(coalesce(p_clean ->> 'number', p_clean ->> 'account'), 4), p_type, nullif(trim(p_extra ->> 'bank_name'), ''), p_extra ->> 'account_type',
            greatest(coalesce((p_extra ->> 'effective')::date, current_date), current_date), p_extra ->> 'detail', current_person_id()) returning id into n;
  return n;
end $$;

-- A number someone else already has on file: worth a look, not a stop. Two people can share a bank account.
create function _number_twin(p_id bigint) returns text language sql stable security definer set search_path = public as $$
  select case when count(*) = 0 then null when min(n.kind) = 'bank' then 'This account is also on file for ' || string_agg(coalesce(p.full_name, v.name), ', ') || '. That is fine for a couple; otherwise call before you verify it.'
              else 'This number is also on file for ' || string_agg(coalesce(p.full_name, v.name), ', ') || '. One of them is wrong.' end
    from locked_numbers m join locked_numbers n on n.org_id = m.org_id and n.kind = m.kind and n.tag = m.tag and n.id <> m.id and n.status in ('Entered', 'Verified')
         and coalesce(n.person, n.vendor) <> coalesce(m.person, m.vendor)
    left join people p on p.id = n.person left join records v on v.id = n.vendor where m.id = p_id
$$;

create function _bank_extra_problem(p jsonb) returns text language sql immutable set search_path = public as $$
  select case when coalesce(trim(p ->> 'bank_name'), '') = '' then 'The bank''s name is missing. Type it as it is on a check.'
              when p ->> 'bank_name' ~ '\d{6,}' then 'That bank name holds a long number. Type only the name of the bank there.'
              when coalesce(p ->> 'account_type', '') not in ('checking', 'savings') then 'Say whether the account is checking or savings. The bank''s file needs to know.' end
$$;

-- ===== an employee's own =====
create function save_my_number(p_kind text, p_data jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); why text; clean jsonb; n bigint;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  if p_kind not in ('tax', 'bank', 'facts') then return jsonb_build_object('allowed', false, 'reason', 'Choose the Social Security number, the bank account, or the name and address.'); end if;
  if not exists (select 1 from payroll_people where person = me and status = 'Active') then return jsonb_build_object('allowed', false, 'reason', 'Payroll does not have you on its list yet. Ask Payroll once HR has finished hiring you.'); end if;
  why := _numbers_stop();
  if why is null and not _mfa_fresh() then why := 'Enter a code from your authenticator app again first. Then do this step once more.'; end if;
  clean := _number_clean(p_kind, p_data);
  why := coalesce(why, case p_kind when 'facts' then _facts_problem(clean) when 'bank' then _bank_extra_problem(p_data) end, _number_problem(_numbers_mode(), p_kind, 'ssn', clean));
  if why is not null then return refuse('payroll.numbers.mine', why); end if;
  n := _keep_number('person', me, p_kind, case when p_kind = 'tax' then 'ssn' end, clean, p_data);
  perform write_audit('payroll.numbers.mine', 'Allowed', format('%s entered their own %s', me, p_kind));
  return jsonb_build_object('allowed', true, 'last4', (select last4 from locked_numbers where id = n), 'next',
    case p_kind when 'bank' then 'Payroll confirms it with you before any pay goes there. Until then you are paid as you are now.' when 'tax' then 'Payroll checks it against your card.' else 'Saved.' end);
end $$;

create function _numbers_of(p_side text, p_owner uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('kind', n.kind, 'type', n.tin_type, 'last4', n.last4, 'bank', n.bank_name, 'account_type', n.account_type, 'status', n.status, 'effective', n.effective,
           'entered_by', _payroll_name(n.entered_by), 'entered_at', n.entered_at, 'mine', n.entered_by = current_person_id(), 'verified_by', _payroll_name(n.verified_by), 'verified_at', n.verified_at,
           'note', _number_twin(n.id)) order by n.kind, n.status), '[]')
    from locked_numbers n where n.status in ('Entered', 'Verified') and case when p_side = 'person' then n.person = p_owner else n.vendor = p_owner end
$$;
create function my_numbers() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', current_person_id() is not null, 'mode', _numbers_mode(), 'numbers', case when current_person_id() is not null then _numbers_of('person', current_person_id()) end)
$$;

-- ===== Payroll for staff, Purchasing for vendors =====
create function _number_owner(p_side text, p_owner text) returns uuid language sql stable security definer set search_path = public as $$
  select case when p_side = 'person' and p_owner ~ '^[0-9a-f-]{36}$' then (select person from payroll_people where person = p_owner::uuid)
              when p_side = 'vendor' then (select id from records where kind = 'vendor' and key = p_owner) end
$$;
create function numbers_for(p_side text, p_owner text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o uuid := _number_owner(p_side, p_owner);
begin
  if not (case when p_side = 'person' then payroll_staff() else finance_staff() end) then return jsonb_build_object('allowed', false, 'reason', 'Payroll sees this for staff, and Purchasing and Accounts Payable for vendors.'); end if;
  if o is null then return jsonb_build_object('allowed', false, 'reason', 'That is not someone on the payroll list or a vendor on file.'); end if;
  return jsonb_build_object('allowed', true, 'mode', _numbers_mode(), 'stop', _numbers_stop(), 'numbers', _numbers_of(p_side, o));
end $$;

create function save_number_for(p_side text, p_owner text, p_kind text, p_data jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; o uuid := _number_owner(p_side, p_owner); why text; clean jsonb; n bigint; act text; typ text; r jsonb;
begin
  act := case when p_side = 'vendor' and p_kind = 'bank' then 'procurement.vendor.bank.enter' when p_side = 'vendor' then 'procurement.vendor.compliance' else 'payroll.setup' end;
  a := authorize(act, case when p_side = 'vendor' then dept_for('purchasing') else 'payroll' end, null, case when p_side = 'person' then array[o] else '{}' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o is null then return refuse(act, 'That is not someone on the payroll list or a vendor on file. Look them up again.'); end if;
  if p_kind not in ('tax', 'bank', 'facts') or (p_side = 'vendor' and p_kind = 'facts' and not (p_data ? 'street')) then return refuse(act, 'Choose the tax number, the bank account, or the name and address. Nothing was saved.'); end if;
  typ := case when p_kind <> 'tax' then null when p_side = 'person' then 'ssn' else p_data ->> 'type' end;
  if p_kind = 'tax' and coalesce(typ, '') not in ('ssn', 'ein', 'itin') then return refuse(act, 'Say which kind of number it is. The W-9 has an EIN or a Social Security number.'); end if;
  why := _numbers_stop();
  if why is null and not _mfa_fresh() then why := 'Enter a code from your authenticator app again first. Then do this step once more.'; end if;
  clean := _number_clean(p_kind, p_data);
  if p_side = 'vendor' and p_kind = 'facts' then clean := clean || jsonb_build_object('business', nullif(trim(p_data ->> 'business'), '')); end if;
  why := coalesce(why, case when p_kind = 'facts' and (p_side = 'person' or clean ->> 'business' is null) then _facts_problem(clean) when p_kind = 'bank' then _bank_extra_problem(p_data) end, _number_problem(_numbers_mode(), p_kind, typ, clean));
  if why is not null then return refuse(act, why); end if;
  if p_side = 'vendor' and p_kind = 'bank' then   -- the step there already is: it holds the vendor's payments until a second person confirms
    r := enter_vendor_bank_details(p_owner, p_data ->> 'bank_name', p_data ->> 'account_type', right(clean ->> 'account', 4), p_data ->> 'note');
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  elsif p_side = 'vendor' and p_kind = 'tax' then
    r := save_vendor_compliance(p_owner, 'w9', 'On file', null, right(clean ->> 'number', 4), p_data ->> 'classification', null);
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  end if;
  n := _keep_number(p_side, o, p_kind, typ, clean, p_data || jsonb_build_object('detail', r ->> 'id'));
  perform write_audit(act, 'Allowed', format('Full %s number sealed for %s %s', p_kind, p_side, p_owner));
  return a || jsonb_build_object('last4', (select last4 from locked_numbers where id = n), 'note', _number_twin(n), 'next', case when p_kind = 'facts' then 'Saved.' else 'A second person now verifies it.' end);
end $$;

-- A verified number takes over from the one before it, which is wiped.
create function _number_verified(p_id bigint, p_how text) returns void language plpgsql security definer set search_path = public as $$
declare n locked_numbers; old bigint;
begin
  select * into n from locked_numbers where id = p_id;
  select id into old from locked_numbers where org_id = n.org_id and kind = n.kind and status = 'Verified' and id <> n.id and coalesce(person, vendor) = coalesce(n.person, n.vendor);
  if old is not null then perform _wipe_number(old, 'Replaced'); end if;
  update locked_numbers set status = 'Verified', verified_by = current_person_id(), verified_at = now(), how_confirmed = p_how where id = p_id;
  if n.person is not null and n.kind = 'bank' then
    insert into deposit_elections (person, effective, bank_name, last4, entered_by) values (n.person, n.effective, n.bank_name, n.last4, n.entered_by);
  end if;
end $$;

create function _too_many_checks() returns boolean language sql stable security definer set search_path = public as $$
  select count(*) >= 5 from number_checks where who = current_person_id() and not matched and at > now() - interval '1 hour'
$$;
create function _number_matches(p_id bigint, p_kind text, p_typed jsonb) returns boolean language plpgsql security definer set search_path = public as $$
declare ok boolean;
begin
  ok := coalesce((select tag = _number_tag(p_kind, _number_clean(p_kind, p_typed)) from locked_numbers where id = p_id), false);
  insert into number_checks (who, matched) values (current_person_id(), ok);
  return ok;
end $$;

-- Is this the number on file? Yes or no, and no more.
create function check_number(p_side text, p_owner text, p_kind text, p_data jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _number_owner(p_side, p_owner); n bigint; ok boolean; act text := case when p_side = 'vendor' then 'procurement.vendor.compliance' else 'payroll.setup' end; a jsonb; why text;
begin
  a := authorize(act, case when p_side = 'vendor' then dept_for('purchasing') else 'payroll' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _numbers_stop();
  if why is null and not _mfa_fresh() then why := 'Enter a code from your authenticator app again first. Then do this step once more.'; end if;
  if why is null and _too_many_checks() then why := 'Five of the numbers you typed in the last hour did not match. Wait an hour, or ask your supervisor to check it.'; end if;
  if why is not null then return refuse(act, why); end if;
  select id into n from locked_numbers where kind = p_kind and status in ('Entered', 'Verified') and coalesce(person, vendor) = o order by status = 'Verified' desc limit 1;
  if n is null then return refuse(act, 'There is no full number on file to check it against. Enter it first.'); end if;
  ok := _number_matches(n, p_kind, p_data);
  perform write_audit(act, 'Allowed', format('Checked the %s number of %s %s: %s', p_kind, p_side, p_owner, case when ok then 'it matched' else 'no match' end));
  return a || jsonb_build_object('matches', ok);
end $$;

-- A second person confirms it: by typing it again from the card or the voided check, or, for a bank account, by calling.
create function verify_number_for(p_side text, p_owner text, p_kind text, p_data jsonb default null, p_how text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _number_owner(p_side, p_owner); n locked_numbers; a jsonb; why text; typed boolean := coalesce(p_data ->> 'number', p_data ->> 'account', '') <> ''; act text; r jsonb;
begin
  select * into n from locked_numbers where kind = p_kind and status = 'Entered' and coalesce(person, vendor) = o;
  act := case when p_side = 'vendor' and p_kind = 'bank' then 'procurement.vendor.bank.verify' when p_side = 'vendor' then 'procurement.vendor.compliance' else 'payroll.setup' end;
  a := authorize(act, case when p_side = 'vendor' then dept_for('purchasing') else 'payroll' end, null, array_remove(array[n.entered_by, case when p_side = 'person' then o end], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _numbers_stop();
  if why is null and not _mfa_fresh() then why := 'Enter a code from your authenticator app again first. Then do this step once more.'; end if;
  if why is null and n.id is null then why := 'There is nothing waiting to be verified there. It may already be done.'; end if;
  if why is null and _too_many_checks() then why := 'Five of the numbers you typed in the last hour did not match. Wait an hour, or ask someone else to verify it.'; end if;
  if why is null and not typed and p_kind = 'tax' then why := 'Type the number again from the card or the W-9. It has to match before it is used.'; end if;
  if why is null and not typed and length(trim(coalesce(p_how, ''))) < 10 then why := 'Say how you confirmed it: who you spoke to, and that you called the number already on file. Or type the account again from the voided check.'; end if;
  if why is null and coalesce(p_how, '') ~ '\d{6,}' and p_how !~ '\d{3}-\d{3}-\d{4}' then why := 'That note holds a long number. Leave account numbers out of notes.'; end if;
  if why is not null then return refuse(act, why); end if;
  if typed and not _number_matches(n.id, p_kind, p_data) then return refuse(act, 'What you typed does not match what is on file. Check the paper; if the number on file is wrong, enter it again.'); end if;
  if p_side = 'vendor' and p_kind = 'bank' then
    r := verify_vendor_bank_details(p_owner, coalesce(nullif(trim(p_how), ''), 'Typed again from the vendor''s paper, and it matched.'));
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  elsif p_side = 'vendor' and p_kind = 'tax' then
    r := verify_vendor_compliance(p_owner, 'w9');
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  end if;
  perform _number_verified(n.id, coalesce(nullif(trim(p_how), ''), 'Typed again and it matched.'));
  perform write_audit(act, 'Allowed', format('Verified the %s number of %s %s', p_kind, p_side, p_owner));
  return a || jsonb_build_object('verified', true);
end $$;

-- A vendor's account that changes the old way, with four digits only, takes the full one with it.
create function _vendor_number_follows() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  perform _wipe_number(n.id, 'Replaced') from locked_numbers n where n.vendor = new.vendor and n.kind = 'bank' and n.status = 'Entered';
  return new;
end $$;
create trigger vendor_number_follows after insert on vendor_bank_details for each row execute function _vendor_number_follows();

create function erase_number(p_side text, p_owner text, p_kind text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _number_owner(p_side, p_owner); r record; done int := 0; dept text := case when p_side = 'vendor' then 'accounts_payable' else 'payroll' end;
begin
  if not chief_over(current_person_id(), dept) then return refuse('payroll.numbers.erase', 'The chief over the office erases a number. Ask them, and say why.'); end if;
  if not _mfa_fresh() then return refuse('payroll.numbers.erase', 'Enter a code from your authenticator app again first. Then do this step once more.'); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('payroll.numbers.erase', 'Erasing needs a reason. It stays in the audit log; the number does not.'); end if;
  for r in select * from locked_numbers where kind = p_kind and status in ('Entered', 'Verified') and coalesce(person, vendor) = o loop
    if cardinality(_holds_on('locked_numbers', o::text, to_jsonb(r) - 'cipher')) > 0 then return refuse('payroll.numbers.erase', 'A legal hold covers this record. It can be erased once the hold is released.'); end if;
    perform _wipe_number(r.id, 'Erased'); done := done + 1;
  end loop;
  if done = 0 then return refuse('payroll.numbers.erase', 'There is no full number there to erase. Nothing changed.'); end if;
  perform write_audit('payroll.numbers.erase', 'Allowed', format('Erased the %s number of %s %s: %s', p_kind, p_side, p_owner, trim(p_reason)));
  return jsonb_build_object('allowed', true, 'erased', done);
end $$;

-- Who still lacks what, a page at a time: the list Payroll and Purchasing work down.
create function numbers_missing(p_side text, p_kind text, p_q text default null, p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
begin
  if not (case when p_side = 'person' then payroll_staff() else finance_staff() end) then return jsonb_build_object('allowed', false, 'reason', 'Payroll sees this for staff, and Purchasing and Accounts Payable for vendors.'); end if;
  return (with who as (select w.person as id, w.person::text as key, p.full_name as name, w.employee_id as code from payroll_people w join people p on p.id = w.person where p_side = 'person' and w.status = 'Active'
                       union all select v.id, v.key, v.name, v.key from records v where p_side = 'vendor' and v.kind = 'vendor'
                                    and case when p_kind = 'bank' then exists (select 1 from vendor_profiles f where f.vendor = v.id and f.payment_method = 'ach') else exists (select 1 from payments y where y.vendor = v.id and y.paid_on >= date_trunc('year', current_date)) end),
     s as (select who.*, case when exists (select 1 from locked_numbers n where n.kind = p_kind and n.status = 'Verified' and coalesce(n.person, n.vendor) = who.id) then null
                              when exists (select 1 from locked_numbers n where n.kind = p_kind and n.status = 'Entered' and coalesce(n.person, n.vendor) = who.id) then case when p_kind = 'facts' then null else 'Waiting to be verified' end else 'Not entered' end as state from who),
     m as (select * from s where state is not null and (nullif(trim(p_q), '') is null or name ilike '%' || trim(p_q) || '%' or code = trim(p_q)))
    select jsonb_build_object('allowed', true, 'mode', _numbers_mode(), 'everyone', (select count(*) from who), 'total', (select count(*) from m), 'waiting', (select count(*) from s where state like 'Waiting%'),
      'rows', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name, 'code', code, 'state', state)), '[]') from (select * from m order by state desc, name limit 50 offset greatest(coalesce(p_offset, 0), 0)) x)));
end $$;

-- For whoever runs the server, when the key changes. Never open to a signed-in person.
create function _numbers_rekey(p_org uuid, p_old text, p_new text) returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update locked_numbers set cipher = extensions.pgp_sym_encrypt(extensions.pgp_sym_decrypt(cipher, p_old), p_new, 'cipher-algo=aes256, s2k-mode=1, s2k-digest-algo=sha256, compress-algo=0'), tag = null
   where org_id = p_org and cipher is not null;
  get diagnostics n = row_count; return n;
end $$;

-- The vendor form and an old note said that whole numbers are never stored. Say what is true now.
do $$ declare f text; begin
  foreach f in array array['enter_vendor_bank_details', 'verify_vendor_bank_details', '_vendor_bank_guard', 'save_vendor_compliance'] loop
    execute (select replace(replace(replace(pg_get_functiondef(p.oid), 'The whole account and routing numbers are deliberately not stored anywhere in this system.', 'A whole account number goes only in the sealed bank form.'),
        'The whole numbers are deliberately not stored anywhere in this system', 'A whole number goes only in the sealed bank form'), 'The whole number is deliberately not stored anywhere in this system.', 'A whole number goes only in the sealed tax ID form.') from pg_proc p where p.proname = f and p.pronamespace = 'public'::regnamespace);
  end loop;
end $$;

select _hand_functions_to_app();
