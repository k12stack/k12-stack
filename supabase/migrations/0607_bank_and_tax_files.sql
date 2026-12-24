-- 0607: files for the bank, Social Security and the IRS, made from released pay and payments.
-- Work order: docs/work-orders/2026-12-23-erp-office-speed.md. Design: docs/design/full-numbers.md.
--
-- K12 Stack makes a file and hands it to the person who asked. It never sends one: the district uploads it to its bank,
-- to Social Security or to the IRS itself. Each file is logged with its totals and fingerprint, and is not kept.
-- The numbers inside come from 0606, so for a real district every file here is off.
--
-- Layouts were read on Dec 23, 2026, and each district proves them with its own bank and with the agencies' test tools:
--   Deposits and vendor payments: Nacha's ACH Guide for Developers (achdevguide.nacha.org), 94-character records.
--   W-2: SSA Specifications for Filing Forms W-2 Electronically (EFW2), tax year 2026. SSA's own text of the RT and RF
--        records was cut off when read, so those two follow a city's published copy of the 2025 layout.
--   1099: IRS Instructions for Forms 1099-MISC and 1099-NEC (Rev. December 2026) for the amounts. The column headings
--        come from the IRS's own template, which a filer downloads from IRIS; ours are in the same order for 1099-NEC.
--   941: IRS Instructions for Form 941 (Rev. March 2026).

-- ===== who the district is, to the bank and the agencies =====
create table district_filing (
  org_id uuid primary key default current_org() references organizations(id) on delete cascade,
  legal_name text not null, ein text not null, street text not null, street2 text, city text not null, state text not null, zip text not null,
  contact_name text not null, contact_phone text not null, contact_email text not null, ssa_user_id text,
  bank_name text, bank_routing text, bank_origin text, bank_company text, bank_company_id text, trs_number text,
  saved_by uuid references people(id), saved_at timestamptz not null default now());
comment on table district_filing is 'The district''s own name, EIN, contact, bank identifiers and TRS number, for the files it makes (0607). No account number.';
select _org_table('district_filing');
create policy office_reads on district_filing for select to authenticated using ((select payroll_staff()) or (select finance_staff()));

create function save_district_filing(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare bad text; e text := _digits(p ->> 'ein'); r text := _digits(p ->> 'bank_routing'); mode text := _numbers_mode();
begin
  if not (chief_over(current_person_id(), 'payroll') or chief_over(current_person_id(), 'accounts_payable')) then return refuse('finance.filing.save', 'The chief over Payroll or Finance sets this. Ask them to check it against the district''s own papers.'); end if;
  if mode <> 'off' and not _mfa_fresh() then return refuse('finance.filing.save', 'Enter a code from your authenticator app again first. Then do this step once more.'); end if;
  bad := case
    when exists (select 1 from unnest(array['legal_name', 'street', 'city', 'state', 'zip', 'contact_name', 'contact_phone', 'contact_email']) k where coalesce(trim(p ->> k), '') = '') then 'Something is missing. The files need the district''s legal name, address, and a contact''s name, phone and email.'
    when p ->> 'state' !~ '^[A-Za-z]{2}$' or p ->> 'zip' !~ '^[0-9]{5}(-?[0-9]{4})?$' then 'The state is two letters and the ZIP is five or nine digits. Fix the address.'
    when p ->> 'contact_email' !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(_digits(p ->> 'contact_phone')) <> 10 then 'The contact needs a ten-digit phone number and an email address. Fix it and save again.'
    when r <> '' and not _routing_ok(r) then 'The bank''s routing number does not check out. Ask the bank for the one it wants on ACH files.'
    when r <> '' and mode = 'made-up' and left(r, 1) <> '9' then 'This is a practice district, so it takes made-up numbers only. Use a routing number that starts with 99, like 990000013.'
    when p ->> 'bank_origin' <> '' and p ->> 'bank_origin' !~ '^[0-9A-Za-z]{9,10}$' or p ->> 'bank_company_id' <> '' and p ->> 'bank_company_id' !~ '^[0-9A-Za-z]{9,10}$' then 'The bank gives each of those as nine or ten letters and digits. Copy them from its set-up letter.'
    when coalesce(p ->> 'trs_number', '') !~ '^([0-9]{1,4})?$' then 'The TRS employer number has up to four digits. Find it on any TRS report.'
    else _number_problem(case when mode = 'made-up' then 'made-up' else 'real' end, 'tax', 'ein', jsonb_build_object('number', e)) end;
  if bad is not null then return refuse('finance.filing.save', bad); end if;
  insert into district_filing (legal_name, ein, street, street2, city, state, zip, contact_name, contact_phone, contact_email, ssa_user_id, bank_name, bank_routing, bank_origin, bank_company, bank_company_id, trs_number, saved_by)
    values (trim(p ->> 'legal_name'), e, trim(p ->> 'street'), nullif(trim(p ->> 'street2'), ''), trim(p ->> 'city'), upper(p ->> 'state'), _digits(p ->> 'zip'), trim(p ->> 'contact_name'), _digits(p ->> 'contact_phone'), trim(p ->> 'contact_email'),
            nullif(trim(p ->> 'ssa_user_id'), ''), nullif(trim(p ->> 'bank_name'), ''), nullif(r, ''), nullif(p ->> 'bank_origin', ''), nullif(trim(p ->> 'bank_company'), ''), nullif(p ->> 'bank_company_id', ''), nullif(p ->> 'trs_number', ''), current_person_id())
  on conflict (org_id) do update set legal_name = excluded.legal_name, ein = excluded.ein, street = excluded.street, street2 = excluded.street2, city = excluded.city, state = excluded.state, zip = excluded.zip,
    contact_name = excluded.contact_name, contact_phone = excluded.contact_phone, contact_email = excluded.contact_email, ssa_user_id = excluded.ssa_user_id, bank_name = excluded.bank_name, bank_routing = excluded.bank_routing,
    bank_origin = excluded.bank_origin, bank_company = excluded.bank_company, bank_company_id = excluded.bank_company_id, trs_number = excluded.trs_number, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('finance.filing.save', 'Allowed', 'The district''s filing details were saved');
  return jsonb_build_object('allowed', true);
end $$;

-- ===== every file that was ever made, without the file =====
create sequence number_file_no start 101;
grant usage on sequence number_file_no to k12_app;
create table number_files (
  id text primary key default 'NF-' || nextval('number_file_no'), org_id uuid not null default current_org() references organizations(id) on delete cascade,
  kind text not null, source text not null, name text not null, lines int not null, total numeric(16,2), left_out int not null default 0, sha256 text not null, again_reason text,
  made_by uuid references people(id), made_at timestamptz not null default now());
comment on table number_files is 'Each bank, tax or TRS file that was made: who, when, how many, how much, and its fingerprint (0607). The file itself is never kept.';
create index number_files_source on number_files (org_id, kind, source);
select _org_table('number_files');
create policy office_reads on number_files for select to authenticated using ((select payroll_staff()) or ((select finance_staff()) and kind in ('Vendor payments', '1099')));
create trigger legal_hold_guard before delete on number_files for each row execute function _legal_hold_guard();

insert into authority_rules (action, role_min, level_min, note, org_id, department)
select x.a, 'Manager', null, x.n, o.id, case when x.a like 'payroll%' then (select u.id from org_units u where u.org_id = o.id and u.id = 'payroll') end
  from organizations o cross join (values ('payroll.file.make', 'Payroll: make a deposit, W-2 or TRS file'), ('finance.file.make', 'Finance: make a vendor payment or 1099 file')) x(a, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- Text and money the way fixed-width files want them.
create function _fw(p text, n int) returns text language sql immutable set search_path = public as $$
  select rpad(left(regexp_replace(translate(upper(translate(coalesce(p, ''), 'áàâäãåéèêëíìîïóòôöõúùûüñçýÁÀÂÄÃÅÉÈÊËÍÌÎÏÓÒÔÖÕÚÙÛÜÑÇÝ', 'aaaaaaeeeeiiiiooooouuuuncyAAAAAAEEEEIIIIOOOOOUUUUNCY')), '’‘', ''''''), '[^A-Z0-9 .,&''/()#-]', ' ', 'g'), n), n)
$$;
create function _fz(p numeric, n int) returns text language plpgsql immutable set search_path = public as $$
declare t text := round(coalesce(p, 0) * 100)::bigint::text;
begin
  if coalesce(p, 0) < 0 or length(t) > n then raise exception 'file_amount' using hint = 'An amount in this file is below zero or too large for its place, so no file was made. Look for a person or vendor whose total for the year is negative.'; end if;
  return lpad(t, n, '0');
end $$;

create function _file_stop(p_action text, p_dept text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize(p_action, p_dept); why text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _numbers_stop();
  if why is null and not _mfa_fresh() then why := 'Enter a code from your authenticator app again first. Then do this step once more.'; end if;
  if why is null and not exists (select 1 from district_filing) then why := 'The district''s own details are not set. The chief over Finance enters the legal name, EIN, contact and bank first.'; end if;
  if why is not null then return refuse(p_action, why); end if;
  return null;
end $$;

-- The same file twice can pay everyone twice, so a second one needs a reason.
create function _made_before(p_kind text, p_source text) returns text language sql stable security definer set search_path = public as $$
  select format('%s made this file on %s (%s). If the bank or agency already has it, a second one would count twice. Say why you need another.', coalesce(_payroll_name(made_by), 'Someone'), to_char(made_at at time zone _tz(), 'FMMon FMDD at FMHH12:MI AM'), id)
    from number_files where kind = p_kind and source = p_source order by made_at desc limit 1
$$;
create function _log_file(p_kind text, p_source text, p_name text, p_text text, p_lines int, p_total numeric, p_left jsonb, p_again text) returns jsonb language plpgsql security definer set search_path = public as $$
declare f text;
begin
  insert into number_files (kind, source, name, lines, total, left_out, sha256, again_reason, made_by)
    values (p_kind, p_source, p_name, p_lines, p_total, jsonb_array_length(p_left), encode(sha256(convert_to(p_text, 'UTF8')), 'hex'), nullif(trim(p_again), ''), current_person_id()) returning id into f;
  perform write_audit('file.make', 'Allowed', format('%s file %s for %s: %s lines, %s, %s left out', p_kind, f, p_source, p_lines, coalesce(to_char(p_total, 'FM$999,999,999,990.00'), 'no total'), jsonb_array_length(p_left)));
  return jsonb_build_object('allowed', true, 'id', f, 'name', p_name, 'text', p_text, 'lines', p_lines, 'total', p_total, 'left_out', p_left);
end $$;

-- ===== direct deposit =====
-- A paycheck goes by deposit when the person's account was verified and its start date has come.
create function _paycheck_method() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if new.method = 'check' and new.net > 0 and exists (select 1 from locked_numbers n where n.org_id = new.org_id and n.person = new.person and n.kind = 'bank' and n.status = 'Verified' and n.effective <= new.pay_date) then
    new.method := 'direct_deposit';
  end if;
  return new;
end $$;
create trigger paycheck_method before insert on paychecks for each row execute function _paycheck_method();

create function _ach_file(p_rows jsonb, p_date date, p_description text) returns text language plpgsql security definer set search_path = public as $$
declare f district_filing; o text; origin text; company text; cid text; now_ timestamp := now() at time zone _tz(); mod_ text; nl text := chr(13) || chr(10); body text := ''; b record; n int := 0; recs int := 1;
        entries int := 0; hash numeric := 0; credit numeric := 0; blocks int; hdr text;
begin
  select * into f from district_filing;
  o := left(f.bank_routing, 8); origin := lpad(coalesce(f.bank_origin, '1' || f.ein), 10, ' '); cid := lpad(coalesce(f.bank_company_id, '1' || f.ein), 10, ' '); company := coalesce(f.bank_company, f.legal_name);
  mod_ := substr('ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789', (select count(*)::int % 36 from number_files where kind in ('Direct deposit', 'Vendor payments', 'Test deposit') and made_at >= date_trunc('day', now() at time zone _tz()) at time zone _tz()) + 1, 1);
  hdr := '101 ' || f.bank_routing || origin || to_char(now_, 'YYMMDDHH24MI') || mod_ || '094101' || _fw(f.bank_name, 23) || _fw(company, 23) || repeat(' ', 8);
  for b in
    with x as (select r.*, row_number() over (order by r.sec desc, r.name, r.owner) as seq from jsonb_to_recordset(p_rows) as r(owner uuid, sec text, routing text, account text, account_type text, amount numeric, code text, name text, info text))
    select sec, count(*)::int as n, count(info)::int as adds, sum(amount) as amt, sum(left(routing, 8)::numeric) as h,
           string_agg('6' || case when account_type = 'savings' then case when amount = 0 then '33' else '32' end else case when amount = 0 then '23' else '22' end end || routing || rpad(account, 17) || _fz(amount, 10)
                      || _fw(code, 15) || _fw(name, 22) || '  ' || case when info is null then '0' else '1' end || o || lpad(seq::text, 7, '0')
                      || case when info is null then '' else nl || '705' || rpad(left(info, 80), 80) || '0001' || lpad(seq::text, 7, '0') end, nl order by seq) as t
      from x group by sec order by sec desc loop
    n := n + 1;
    body := body || nl || '5220' || _fw(company, 16) || repeat(' ', 20) || cid || b.sec || _fw(p_description, 10) || to_char(p_date, 'YYMMDD') || to_char(p_date, 'YYMMDD') || '   1' || o || lpad(n::text, 7, '0')
      || nl || b.t || nl || '8220' || lpad((b.n + b.adds)::text, 6, '0') || lpad(right(b.h::bigint::text, 10), 10, '0') || repeat('0', 12) || _fz(b.amt, 12) || cid || repeat(' ', 25) || o || lpad(n::text, 7, '0');
    entries := entries + b.n + b.adds; hash := hash + b.h; credit := credit + b.amt; recs := recs + b.n + b.adds + 2;
  end loop;
  recs := recs + 1; blocks := ceil(recs / 10.0);
  return hdr || body || nl || '9' || lpad(n::text, 6, '0') || lpad(blocks::text, 6, '0') || lpad(entries::text, 8, '0') || lpad(right(hash::bigint::text, 10), 10, '0') || repeat('0', 12) || _fz(credit, 12) || repeat(' ', 39)
    || repeat(nl || repeat('9', 94), blocks * 10 - recs) || nl;
end $$;

create function _bank_day_note(p date) returns text language sql stable set search_path = public as $$
  select case when p < current_date then 'That pay date has passed, so the bank will use its next banking day.' when extract(isodow from p) > 5 then 'That date is a weekend. The bank will use its next banking day, so people may be paid late.' end
$$;

-- p_source: a pay run (PR-...), a payment run (RUN-...), or 'test' for a zero-dollar test of each new account.
create function make_bank_file(p_source text, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' set jit = off as $$
declare a jsonb; r pay_runs; v payment_runs; rows_ jsonb; left_ jsonb; kind_ text; day date; f district_filing; why text; txt text; act text; out_ jsonb; total numeric;
begin
  act := case when p_source like 'RUN-%' then 'finance.file.make' else 'payroll.file.make' end;
  a := _file_stop(act, case when act = 'payroll.file.make' then 'payroll' end);
  if a is not null then return a; end if;
  select * into f from district_filing;
  if f.bank_routing is null or f.bank_name is null then return refuse(act, 'The district''s bank is not set. The chief over Finance enters the bank''s name and routing number first.'); end if;
  if p_source like 'PR-%' then
    select * into r from pay_runs where id = p_source;
    if r.status is distinct from 'Released' then return refuse(act, 'Only a released pay run has pay to send. Release it first.'); end if;
    kind_ := 'Direct deposit'; day := r.pay_date;
    with c as (select k.person, k.net, k.id from paychecks k where k.run = p_source and k.status = 'Issued' and k.method = 'direct_deposit' and k.net > 0),
         n as (select * from _open_numbers('bank', 'person', (select array_agg(person) from c)))
    select jsonb_agg(jsonb_build_object('owner', c.person, 'sec', 'PPD', 'routing', n.d ->> 'routing', 'account', n.d ->> 'account', 'account_type', n.account_type, 'amount', c.net, 'code', coalesce(w.employee_id, c.id), 'name', p.full_name)) filter (where n.status = 'Verified'),
           coalesce(jsonb_agg(jsonb_build_object('name', p.full_name, 'amount', c.net, 'why', 'Has no verified account now. Void this paycheck and reissue it as a printed check.')) filter (where n.status is distinct from 'Verified'), '[]')
      into rows_, left_ from c join people p on p.id = c.person left join payroll_people w on w.person = c.person left join n on n.owner = c.person;
  elsif p_source like 'RUN-%' then
    select * into v from payment_runs where id = p_source;
    if v.status is distinct from 'Released' then return refuse(act, 'Only a released payment run has money to send. Release it first.'); end if;
    kind_ := 'Vendor payments'; day := greatest(v.run_date, current_date);
    with g as (select coalesce(y.paid_with, y.id) as id, y.vendor, sum(y.amount) as amount, count(*) as bills, string_agg(i.invoice_no, ', ' order by i.invoice_no) as nos from payments y join invoices i on i.id = y.invoice
                where y.run = p_source and y.method = 'ach' and y.status = 'Issued' group by 1, 2),
         n as (select * from _open_numbers('bank', 'vendor', (select array_agg(distinct vendor) from g))),
         t as (select l.vendor, l.tin_type from locked_numbers l where l.kind = 'tax' and l.status in ('Entered', 'Verified') and l.vendor in (select vendor from g))
    select jsonb_agg(jsonb_build_object('owner', g.vendor, 'sec', case when exists (select 1 from t where t.vendor = g.vendor and t.tin_type in ('ssn', 'itin')) then 'PPD' else 'CCD' end, 'routing', n.d ->> 'routing', 'account', n.d ->> 'account', 'account_type', n.account_type,
             'amount', g.amount, 'code', g.id, 'name', w.name, 'info', case when g.bills = 1 then 'RMR*IV*' || regexp_replace(g.nos, '[*\\~]', ' ', 'g') || '**' || to_char(g.amount, 'FM9999999990.00') || '\' else 'NTE*ZZZ*INVOICES ' || regexp_replace(left(g.nos, 54), '[*\\~]', ' ', 'g') || '\' end)) filter (where n.status = 'Verified'),
           coalesce(jsonb_agg(jsonb_build_object('name', w.name, 'amount', g.amount, 'why', 'The full account is not entered and verified. Enter it on the Vendors screen, or void the payment and send a check.')) filter (where n.status is distinct from 'Verified'), '[]')
      into rows_, left_ from g join records w on w.id = g.vendor left join n on n.owner = g.vendor;
  elsif p_source = 'test' then
    kind_ := 'Test deposit'; day := current_date + 1; left_ := '[]';
    select jsonb_agg(jsonb_build_object('owner', n.owner, 'sec', 'PPD', 'routing', n.d ->> 'routing', 'account', n.d ->> 'account', 'account_type', n.account_type, 'amount', 0, 'code', w.employee_id, 'name', p.full_name))
      into rows_ from _open_numbers('bank', 'person', (select array_agg(l.person) from locked_numbers l where l.kind = 'bank' and l.person is not null and l.status in ('Entered', 'Verified') and l.prenoted_at is null)) n
      join people p on p.id = n.owner left join payroll_people w on w.person = n.owner;
    p_again := coalesce(p_again, 'New accounts only');
  else return refuse(act, 'Choose a pay run, a payment run or the test of new accounts. Nothing was made.'); end if;
  if rows_ is null then return refuse(act, case when jsonb_array_length(left_) > 0 then 'No one in it has a full, verified account, so there is nothing to send. Enter and verify them first.' when p_source = 'test' then 'Every account on file has already been tested. There is nothing new to send.' else 'Everyone in it is paid by check. There is nothing to send to the bank.' end); end if;
  why := _made_before(kind_, p_source);
  if why is not null and coalesce(trim(p_again), '') = '' then return refuse(act, why) || '{"again": true}'; end if;
  begin
    txt := _ach_file(rows_, day, case kind_ when 'Direct deposit' then 'PAYROLL' when 'Vendor payments' then 'PAYMENT' else 'TEST' end);
  exception when others then if sqlerrm <> 'file_amount' then raise; end if; return refuse(act, 'One payment is too large for a bank file, which holds up to $99,999,999.99. Pay it another way.'); end;
  if p_source = 'test' then update locked_numbers set prenoted_at = now() where person in (select (x ->> 'owner')::uuid from jsonb_array_elements(rows_) x) and kind = 'bank' and status in ('Entered', 'Verified') and prenoted_at is null; end if;
  select sum((x ->> 'amount')::numeric) into total from jsonb_array_elements(rows_) x;
  out_ := _log_file(kind_, p_source, lower(regexp_replace(kind_, ' ', '-', 'g')) || '-' || lower(p_source) || '-' || to_char(day, 'YYYY-MM-DD') || '.ach', txt, jsonb_array_length(rows_), total, left_, p_again);
  return out_ || jsonb_build_object('note', _bank_day_note(day), 'date', day);
end $$;

-- ===== W-2 =====
alter table deduction_codes add column w2_box text check (w2_box in ('D', 'E', 'F', 'G', 'H', 'W', 'AA', 'BB', 'DD', '10'));
comment on column deduction_codes.w2_box is 'Where a W-2 shows this code: box 12 letter, or 10 for dependent care (0607). Empty: nowhere.';
create function set_deduction_w2(p_code text, p_box text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('payroll.setup', 'payroll');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(p_box, '') is not null and p_box not in ('D', 'E', 'F', 'G', 'H', 'W', 'AA', 'BB', 'DD', '10') then return refuse('payroll.setup', 'That is not a W-2 box this file can fill. Choose one from the list.'); end if;
  update deduction_codes set w2_box = nullif(p_box, '') where code = p_code;
  if not found then return refuse('payroll.setup', 'There is no such deduction code. Look at the list again.'); end if;
  perform write_audit('payroll.setup', 'Allowed', format('Deduction %s goes in W-2 box %s', p_code, coalesce(nullif(p_box, ''), 'none')));
  return a;
end $$;

-- One row for each person: what was released here, and what the old system paid earlier in the year (its codes are
-- FIT_WAGES, SS_WAGES, MED_WAGES, FIT, SS, MED, TRS and the district's own deduction codes).
create function _w2_rows(p_year int) returns table (person uuid, employee_id text, wages numeric, fit numeric, ss_wages numeric, ss numeric, med_wages numeric, med numeric, trs numeric, boxes jsonb, gap text)
language sql stable security definer set search_path = public set jit = off as $$
  with ln as materialized (select l.* from pay_run_lines l join pay_runs x on x.id = l.run where x.status = 'Released' and extract(year from x.pay_date) = p_year
                             and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')),
  f as (select l.person, coalesce(sum(l.amount) filter (where l.kind = 'earning' and e.federal_taxable is distinct from false), 0) - coalesce(sum(l.amount) filter (where (l.kind = 'deduction' and d.reduces_federal) or l.code = 'TRS'), 0) as wages,
               coalesce(sum(l.amount) filter (where l.code = 'FIT'), 0) as fit, coalesce(sum((l.inputs ->> 'ss_wage')::numeric) filter (where l.code = 'SS'), 0) as ss_wages, coalesce(sum(l.amount) filter (where l.code = 'SS'), 0) as ss,
               coalesce(sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'MED'), 0) as med_wages, coalesce(sum(l.amount) filter (where l.code = 'MED'), 0) as med, coalesce(sum(l.amount) filter (where l.code = 'TRS'), 0) as trs
          from ln l left join earning_codes e on e.code = l.code left join deduction_codes d on d.code = l.code group by 1),
  o as (select w.person, sum(y.amount) filter (where y.code = 'FIT_WAGES') as wages, sum(y.amount) filter (where y.code = 'FIT') as fit, sum(y.amount) filter (where y.code = 'SS_WAGES') as ss_wages, sum(y.amount) filter (where y.code = 'SS') as ss,
               sum(y.amount) filter (where y.code = 'MED_WAGES') as med_wages, sum(y.amount) filter (where y.code = 'MED') as med, sum(y.amount) filter (where y.code = 'TRS') as trs
          from payroll_ytd_opening y join payroll_people w on w.employee_id = y.employee_id where y.tax_year = p_year and y.code <> 'CONTRACT_PAID' group by 1),
  bx as (select z.person, jsonb_object_agg(z.box, z.amt) as boxes from (
           select q.person, d.w2_box as box, sum(q.amount) as amt from (select l.person, l.code, l.amount from ln l where l.kind in ('deduction', 'employer')
                    union all select w.person, y.code, y.amount from payroll_ytd_opening y join payroll_people w on w.employee_id = y.employee_id where y.tax_year = p_year) q
             join deduction_codes d on d.code = q.code and d.w2_box is not null group by 1, 2 having sum(q.amount) <> 0) z group by 1)
  select coalesce(f.person, o.person), w.employee_id, coalesce(f.wages, 0) + coalesce(o.wages, 0), coalesce(f.fit, 0) + coalesce(o.fit, 0), coalesce(f.ss_wages, 0) + coalesce(o.ss_wages, 0), coalesce(f.ss, 0) + coalesce(o.ss, 0),
         coalesce(f.med_wages, 0) + coalesce(o.med_wages, 0), coalesce(f.med, 0) + coalesce(o.med, 0), coalesce(f.trs, 0) + coalesce(o.trs, 0), coalesce(bx.boxes, '{}'),
         case when o.person is not null and (o.wages is null or o.med_wages is null) then 'The old system''s pay for this year came over without its taxable wages (FIT_WAGES and MED_WAGES). Load them, or their W-2 would be short.' end
    from f full join o on o.person = f.person left join payroll_people w on w.person = coalesce(f.person, o.person) left join bx on bx.person = coalesce(f.person, o.person)
$$;

create function make_w2_file(p_year int, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '90s' set jit = off set work_mem = '64MB' as $$
declare a jsonb; f district_filing; why text; nl text := chr(13) || chr(10); txt text; left_ jsonb; n int; total numeric; re text; ra text; g record; body text := '';
begin
  a := _file_stop('payroll.file.make', 'payroll');
  if a is not null then return a; end if;
  if p_year is null or p_year not between 2026 and extract(year from current_date)::int then return refuse('payroll.file.make', 'Choose 2026 or a later year that has been paid. Earlier years were paid by the old system.'); end if;
  why := _made_before('W-2', p_year::text);
  if why is not null and coalesce(trim(p_again), '') = '' then return refuse('payroll.file.make', why) || '{"again": true}'; end if;
  select * into f from district_filing;
  if f.ssa_user_id is null then return refuse('payroll.file.make', 'The file needs the BSO User ID that Social Security gave whoever submits it. The chief over Finance adds it to the district''s details.'); end if;
  drop table if exists pg_temp.w2_;
  create temp table w2_ on commit drop as
    with w as (select * from _w2_rows(p_year) x where x.wages <> 0 or x.med_wages <> 0 or x.fit <> 0),
         t as (select * from _open_numbers('tax', 'person', (select array_agg(person) from w))), c as (select * from _open_numbers('facts', 'person', (select array_agg(person) from w)))
    select w.*, p.full_name, t.d ->> 'number' as ssn, c.d as c,
           case when w.gap is not null then w.gap when t.status is distinct from 'Verified' then 'No verified Social Security number.' when c.d is null then 'No legal name and address.'
                when least(w.wages, w.fit, w.ss_wages, w.ss, w.med_wages, w.med) < 0 then 'A total for the year is below zero. Correct it with an adjustment.' end as why
      from w join people p on p.id = w.person left join t on t.owner = w.person left join c on c.owner = w.person;
  select coalesce(jsonb_agg(jsonb_build_object('name', full_name, 'amount', wages, 'why', w2_.why) order by full_name), '[]') into left_ from w2_ where w2_.why is not null;
  select count(*), sum(wages) into n, total from w2_ where w2_.why is null;
  if n = 0 then return refuse('payroll.file.make', case when jsonb_array_length(left_) = 0 then 'No one was paid here that year. Nothing was made.' else 'No one has all three: a verified Social Security number, a legal name and an address. Fill them in first.' end) || jsonb_build_object('left_out', left_); end if;
  ra := 'RA' || f.ein || rpad(upper(f.ssa_user_id), 8) || repeat(' ', 9) || repeat(' ', 7) || '99' || _fw(f.legal_name, 57) || _fw(f.street2, 22) || _fw(f.street, 22) || _fw(f.city, 22) || f.state || rpad(f.zip, 9) || repeat(' ', 5 + 40)
     || _fw(f.legal_name, 57) || _fw(f.street2, 22) || _fw(f.street, 22) || _fw(f.city, 22) || f.state || rpad(f.zip, 9);
  ra := rpad(ra, 395) || _fw(f.contact_name, 27) || rpad(f.contact_phone, 15) || repeat(' ', 5 + 3) || rpad(left(f.contact_email, 40), 40) || repeat(' ', 14) || 'L';
  -- RA column 29 says whether this replaces a file SSA sent back. A second file is made as a new one.
  ra := overlay(ra placing '0' from 29);
  txt := rpad(ra, 512);
  -- An employer files its Medicare-only people (Q) apart from those in Social Security (R).
  for g in select case when ss_wages > 0 then 'R' else 'Q' end as code, count(*) as n,
              string_agg('RW' || ssn || _fw(c ->> 'first', 15) || _fw(c ->> 'middle', 15) || _fw(c ->> 'last', 20) || _fw(c ->> 'suffix', 4) || _fw(c ->> 'street2', 22) || _fw(c ->> 'street', 22) || _fw(c ->> 'city', 22) || upper(c ->> 'state') || rpad(_digits(c ->> 'zip'), 9)
                || repeat(' ', 45) || _fz(wages, 11) || _fz(fit, 11) || _fz(ss_wages, 11) || _fz(ss, 11) || _fz(med_wages, 11) || _fz(med, 11) || repeat('0', 11) || repeat(' ', 11) || _fz((boxes ->> '10')::numeric, 11)
                || _fz((boxes ->> 'D')::numeric, 11) || _fz((boxes ->> 'E')::numeric, 11) || _fz((boxes ->> 'F')::numeric, 11) || _fz((boxes ->> 'G')::numeric, 11) || _fz((boxes ->> 'H')::numeric, 11) || repeat(' ', 11) || repeat('0', 11) || _fz((boxes ->> 'W')::numeric, 11)
                || repeat('0', 22) || repeat(' ', 11) || repeat('0', 33) || _fz((boxes ->> 'AA')::numeric, 11) || _fz((boxes ->> 'BB')::numeric, 11) || _fz((boxes ->> 'DD')::numeric, 11) || repeat('0', 11) || ' 0 ' || case when trs > 0 or boxes ?| array['D', 'E', 'F', 'G', 'H', 'AA', 'BB'] then '1' else '0' end || '0' || repeat(' ', 23), nl order by c ->> 'last', c ->> 'first', person) as rw,
              sum(wages) as wages, sum(fit) as fit, sum(ss_wages) as ssw, sum(ss) as ss, sum(med_wages) as mw, sum(med) as med,
              sum((boxes ->> '10')::numeric) as b10, sum((boxes ->> 'D')::numeric) as d, sum((boxes ->> 'E')::numeric) as e, sum((boxes ->> 'F')::numeric) as f, sum((boxes ->> 'G')::numeric) as g, sum((boxes ->> 'H')::numeric) as h,
              sum((boxes ->> 'W')::numeric) as w, sum((boxes ->> 'DD')::numeric) as dd, sum((boxes ->> 'AA')::numeric) as aa, sum((boxes ->> 'BB')::numeric) as bb
             from w2_ where w2_.why is null group by 1 order by 1 desc loop
    re := 'RE' || p_year || ' ' || f.ein || repeat(' ', 9) || '0' || repeat(' ', 4 + 9) || _fw(f.legal_name, 57) || _fw(f.street2, 22) || _fw(f.street, 22) || _fw(f.city, 22) || f.state || rpad(f.zip, 9) || 'S';
    re := rpad(rpad(rpad(re, 218) || g.code || ' 0', 221) || _fw(f.contact_name, 27) || rpad(f.contact_phone, 15) || repeat(' ', 15) || rpad(left(f.contact_email, 40), 40), 512);
    body := body || nl || re || nl || g.rw || nl || rpad('RT' || lpad(g.n::text, 7, '0') || _fz(g.wages, 15) || _fz(g.fit, 15) || _fz(g.ssw, 15) || _fz(g.ss, 15) || _fz(g.mw, 15) || _fz(g.med, 15) || repeat('0', 15) || repeat(' ', 15) || _fz(g.b10, 15)
      || _fz(g.d, 15) || _fz(g.e, 15) || _fz(g.f, 15) || _fz(g.g, 15) || _fz(g.h, 15) || repeat(' ', 15) || repeat('0', 15) || _fz(g.w, 15) || repeat('0', 30) || _fz(g.dd, 15) || repeat('0', 60) || _fz(g.aa, 15) || _fz(g.bb, 15), 512);
  end loop;
  txt := txt || body || nl || rpad('RF' || repeat(' ', 5) || lpad(n::text, 9, '0'), 512) || nl;
  return _log_file('W-2', p_year::text, 'w2report-' || p_year || '.txt', txt, n, total, left_, p_again)
    || jsonb_build_object('note', 'Run it through Social Security''s AccuWage first, then upload it to Business Services Online yourself.');
end $$;

-- ===== 1099 =====
create table information_return_limits (tax_year int not null, box text not null, amount numeric(12,2) not null, source_ref text not null, primary key (tax_year, box));
comment on table information_return_limits is 'The amount in a year from which a 1099 box is reported, from the IRS instructions (0607). Loaded only by migration.';
alter table information_return_limits enable row level security;
create policy everyone_reads on information_return_limits for select to authenticated using (true);
grant select on information_return_limits to authenticated, k12_app;
insert into information_return_limits select 2026, b, 2000, 'IRS Instructions for Forms 1099-MISC and 1099-NEC (Rev. December 2026), read Dec 23, 2026' from unnest(array['NEC', 'LEGAL', 'RENT', 'MEDICAL']) b;

create table tax_form_objects (object text not null check (object ~ '^[0-9]{4}$'), box text check (box in ('NEC', 'LEGAL', 'RENT', 'MEDICAL')), org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, object));
comment on table tax_form_objects is 'Where a district changed which 1099 box an object code goes in, or took it off the list with an empty box (0607). The starting list is _tax_box_start().';
select _org_table('tax_form_objects');
create policy finance_reads on tax_form_objects for select to authenticated using ((select finance_staff()));
-- A starting list from the state's account code guide, for the district's accountant to confirm. UNVERIFIED — LEGAL REVIEW REQUIRED.
create function _tax_box_start() returns table (object text, box text) language sql immutable set search_path = public as $$
  values ('6211', 'LEGAL'), ('6212', 'NEC'), ('6219', 'NEC'), ('6249', 'NEC'), ('6269', 'RENT'), ('6291', 'NEC'), ('6299', 'NEC') $$;
create function _tax_boxes() returns table (object text, box text, ours boolean) language sql stable security definer set search_path = public as $$
  select coalesce(t.object, s.object), case when t.object is not null then t.box else s.box end, t.object is not null from _tax_box_start() s full join (select * from tax_form_objects where org_id = current_org()) t on t.object = s.object $$;
create function tax_form_object_list() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'Accounts Payable, Purchasing and the chief over Finance see this. Ask one of them.'); end if;
  return jsonb_build_object('allowed', true, 'rows', (select coalesce(jsonb_agg(to_jsonb(x) order by x.object), '[]') from (select * from _tax_boxes() where box is not null) x));
end $$;
create function set_tax_form_object(p_object text, p_box text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.file.make');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_object, '') !~ '^[0-9]{4}$' or nullif(p_box, '') is not null and p_box not in ('NEC', 'LEGAL', 'RENT', 'MEDICAL') then return refuse('finance.file.make', 'An object code has four digits, and goes in one of four boxes. Choose both from the lists.'); end if;
  insert into tax_form_objects (object, box) values (p_object, nullif(p_box, '')) on conflict (org_id, object) do update set box = excluded.box;
  perform write_audit('finance.file.make', 'Allowed', format('Object %s goes in 1099 box %s', p_object, coalesce(nullif(p_box, ''), 'none')));
  return a;
end $$;

create table vendor_tax_choices (vendor uuid not null references records(id) on delete cascade, tax_year int not null, choice text not null check (choice in ('Report', 'Leave out')), reason text not null, set_by uuid references people(id), set_at timestamptz not null default now(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, vendor, tax_year));
comment on table vendor_tax_choices is 'A person''s decision that a vendor does or does not get a 1099 for a year, with the reason (0607).';
select _org_table('vendor_tax_choices');
create policy finance_reads on vendor_tax_choices for select to authenticated using ((select finance_staff()));
create trigger legal_hold_guard before delete on vendor_tax_choices for each row execute function _legal_hold_guard();
create function choose_vendor_tax_form(p_vendor_key text, p_year int, p_choice text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.file.make'); v uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null then return refuse('finance.file.make', 'There is no such vendor. Look it up on the Vendors screen.'); end if;
  if nullif(p_choice, '') is null then delete from vendor_tax_choices where vendor = v and tax_year = p_year;
  elsif p_choice not in ('Report', 'Leave out') or coalesce(trim(p_reason), '') = '' then return refuse('finance.file.make', 'Choose Report or Leave out, and say why. An auditor will ask.');
  else insert into vendor_tax_choices (vendor, tax_year, choice, reason, set_by) values (v, p_year, p_choice, trim(p_reason), current_person_id())
         on conflict (org_id, vendor, tax_year) do update set choice = excluded.choice, reason = excluded.reason, set_by = excluded.set_by, set_at = now(); end if;
  perform write_audit('finance.file.make', 'Allowed', format('1099 for %s in %s: %s. %s', p_vendor_key, p_year, coalesce(nullif(p_choice, ''), 'by the rules'), coalesce(p_reason, '')));
  return a;
end $$;

-- Someone who chose Report for a vendor with nothing on the list of object codes means all of it, so all of it is a 1099-NEC.
-- Each vendor paid by check or ACH in the year, what each box comes to, and what the rules say. Cards are left to the
-- card company, as the IRS instructions say. A corporation is reported only for legal and medical payments.
create function _vendor_tax_rows(p_year int) returns table (vendor uuid, vendor_key text, name text, classification text, nec numeric, rent numeric, medical numeric, paid numeric, state text, why text, choice text, tin text, tin_type text)
language sql stable security definer set search_path = public set jit = off as $$
  with p as materialized (select y.vendor, y.invoice, sum(y.amount) as amount from payments y where y.status = 'Issued' and y.method <> 'card' and y.paid_on >= make_date(p_year, 1, 1) and y.paid_on < make_date(p_year + 1, 1, 1) group by 1, 2),
  s as (select p.vendor, p.invoice, p.amount, l.obj, case when sum(l.amt) over (partition by p.invoice) <> 0 then p.amount * l.amt / sum(l.amt) over (partition by p.invoice) else 0 end as part
          from p left join lateral (select a.data -> 'fasrg' ->> 'object' as obj, sum(g.amount) as amt from ledger g join records a on a.id = g.account where g.source = p.invoice and g.kind = 'expense' group by 1
                                    union all select a.data -> 'fasrg' ->> 'object', 1 from invoices i join records a on a.id = i.account where i.id = p.invoice and not exists (select 1 from ledger g where g.source = p.invoice and g.kind = 'expense')) l on true),
  b as (select s.vendor, coalesce(sum(part) filter (where o.box = 'NEC'), 0) as svc, coalesce(sum(part) filter (where o.box = 'LEGAL'), 0) as legal, coalesce(sum(part) filter (where o.box = 'RENT'), 0) as rent, coalesce(sum(part) filter (where o.box = 'MEDICAL'), 0) as med
          from s left join _tax_boxes() o on o.object = s.obj group by 1),
  t as (select vendor, sum(amount) as paid from p group by 1),
  k as (select b.*, t.paid, v.key, v.name, w.tax_classification as cls, c.choice, c.reason, n.last4, n.tin_type, n.status as nst,
               coalesce(w.tax_classification, '') ~* 'corporation|\mcorp\M|s.?corp|c.?corp' as corp, coalesce(w.tax_classification, '') ~* 'exempt|government|non.?profit' as exempt
          from b join t using (vendor) join records v on v.id = b.vendor left join vendor_compliance w on w.vendor = b.vendor and w.kind = 'w9' left join vendor_tax_choices c on c.vendor = b.vendor and c.tax_year = p_year
          left join lateral (select l.last4, l.tin_type, l.status from locked_numbers l where l.vendor = b.vendor and l.kind = 'tax' and l.status in ('Entered', 'Verified') order by l.status = 'Verified' desc limit 1) n on true),
  m as (select k.*, case when choice = 'Leave out' then 0 when choice = 'Report' then case when svc + legal + k.rent + k.med = 0 then paid else svc + legal end when exempt then 0 when corp then legal else svc + legal end as n_, case when choice = 'Leave out' or choice is null and (exempt or corp) then 0 else k.rent end as r_, case when choice = 'Leave out' or choice is null and exempt then 0 else k.med end as m_,
               (select amount from information_return_limits x where x.tax_year = p_year and x.box = 'NEC') as lim from k),
  z as (select m.*, case when n_ >= lim or choice = 'Report' then round(n_, 2) else 0 end as nec_, case when r_ >= lim or choice = 'Report' then round(r_, 2) else 0 end as rent_, case when m_ >= lim or choice = 'Report' then round(m_, 2) else 0 end as med_ from m)
  select z.vendor, z.key, z.name, z.cls, z.nec_, z.rent_, z.med_, z.paid,
         case when lim is null then 'No limit loaded' when choice = 'Leave out' then 'Left out' when nec_ + rent_ + med_ = 0 then 'Not reported' when nst = 'Verified' then 'Ready' else 'Needs a tax number' end,
         case when lim is null then 'The IRS amount for that year is not loaded yet.' when choice is not null then z.reason when nec_ + rent_ + med_ > 0 then case when z.cls is null then 'The W-9''s tax classification is not recorded, so it is counted as reportable.' end
              when exempt then 'The W-9 says it is exempt or a government.' when corp and svc + z.rent > 0 then 'A corporation. Only legal and medical payments are reported.' when svc + legal + z.rent + z.med = 0 then 'Goods, travel or other pay that is not on the list of reportable object codes.' else format('Under %s for the year.', to_char(lim, 'FM$999,990')) end,
         choice, z.last4, z.tin_type
    from z
$$;
create function vendor_tax_forms(p_year int, p_state text default null, p_q text default null, p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set statement_timeout = '30s' as $$
begin
  if not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'Accounts Payable, Purchasing and the chief over Finance see this. Ask one of them.'); end if;
  return (with r as materialized (select * from _vendor_tax_rows(p_year)), m as (select * from r where (nullif(p_state, '') is null or state = p_state) and (nullif(trim(p_q), '') is null or name ilike '%' || trim(p_q) || '%' or vendor_key ilike trim(p_q) || '%'))
    select jsonb_build_object('allowed', true, 'year', p_year, 'mode', _numbers_mode(), 'limit', (select amount from information_return_limits where tax_year = p_year and box = 'NEC'), 'source', (select source_ref from information_return_limits where tax_year = p_year and box = 'NEC'),
      'states', (select coalesce(jsonb_object_agg(state, n), '{}') from (select state, count(*) as n from r group by 1) q), 'sums', (select jsonb_build_object('nec', coalesce(sum(nec), 0), 'rent', coalesce(sum(rent), 0), 'medical', coalesce(sum(medical), 0), 'paid', coalesce(sum(paid), 0)) from r),
      'total', (select count(*) from m), 'rows', (select coalesce(jsonb_agg(to_jsonb(x) - 'vendor'), '[]') from (select * from m order by state = 'Needs a tax number' desc, nec + rent + medical desc, paid desc, name limit 50 offset greatest(coalesce(p_offset, 0), 0)) x),
      'files', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'at', made_at, 'by', _payroll_name(made_by), 'lines', lines, 'total', total, 'name', name) order by made_at desc), '[]') from number_files where kind = '1099' and source like p_year || '%')));
end $$;

create function _csv(p text) returns text language sql immutable set search_path = public as $$ select case when p ~ '[",\r\n]' then '"' || replace(p, '"', '""') || '"' else coalesce(p, '') end $$;
create function make_1099_file(p_year int, p_form text, p_part int default 1, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare a jsonb; f district_filing; bad text; txt text; left_ jsonb; n int; total numeric; parts int; src text := p_year || ' ' || p_form || ' ' || coalesce(p_part, 1); head text;
begin
  a := _file_stop('finance.file.make', null);
  if a is not null then return a; end if;
  if coalesce(p_form, '') not in ('NEC', 'MISC') then return refuse('finance.file.make', 'Choose 1099-NEC or 1099-MISC. Each goes in its own file.'); end if;
  if not exists (select 1 from information_return_limits where tax_year = p_year) then return refuse('finance.file.make', 'The IRS amount for that year is not loaded yet. Nothing was made.'); end if;
  bad := _made_before('1099', src);
  if bad is not null and coalesce(trim(p_again), '') = '' then return refuse('finance.file.make', bad) || '{"again": true}'; end if;
  select * into f from district_filing;
  drop table if exists pg_temp.nr_;
  create temp table nr_ on commit drop as
    with r as (select * from _vendor_tax_rows(p_year) x where x.state in ('Ready', 'Needs a tax number') and case when p_form = 'NEC' then x.nec else x.rent + x.medical end > 0),
         t as (select * from _open_numbers('tax', 'vendor', (select array_agg(vendor) from r))), c as (select * from _open_numbers('facts', 'vendor', (select array_agg(vendor) from r)))
    select r.*, t.d ->> 'number' as num, c.d as c, case when t.status is distinct from 'Verified' then 'No verified tax number.' when c.d ->> 'street' is null or c.d ->> 'city' is null or c.d ->> 'state' is null or c.d ->> 'zip' is null then 'No full mailing address.'
           when r.tin_type <> 'ein' and (c.d ->> 'first' is null or c.d ->> 'last' is null) then 'A person''s first and last name are needed with a Social Security number.' end as stop, 0::bigint as k from r left join t on t.owner = r.vendor left join c on c.owner = r.vendor;
  update nr_ set k = q.k from (select vendor, row_number() over (order by name, vendor_key) as k from nr_ where stop is null) q where q.vendor = nr_.vendor;
  select coalesce(jsonb_agg(jsonb_build_object('name', name, 'amount', case when p_form = 'NEC' then nec else rent + medical end, 'why', stop) order by name), '[]') into left_ from nr_ where stop is not null;
  select ceil(count(*) / 100.0)::int into parts from nr_ where stop is null;
  if parts = 0 or coalesce(p_part, 1) not between 1 and parts then return refuse('finance.file.make', case when jsonb_array_length(left_) > 0 then 'No vendor has both a verified tax number and a full address. Fill them in first.' else 'No vendor needs that form for that year. Nothing was made.' end) || jsonb_build_object('left_out', left_); end if;
  head := 'Form Type,Tax Year,Payer TIN Type,Payer Taxpayer ID Number,Payer Name Type,Payer Business or Entity Name Line 1,Payer Business or Entity Name Line 2,Payer First Name,Payer Middle Name,Payer Last Name (Surname),Payer Suffix,Payer Country,Payer Address Line 1,Payer Address Line 2,Payer City/Town,Payer State/Province/Territory,Payer ZIP/Postal Code,Payer Phone Type,Payer Phone,Recipient TIN Type,Recipient Taxpayer ID Number,Recipient Name Type,Recipient Business or Entity Name Line 1,Recipient Business or Entity Name Line 2,Recipient First Name,Recipient Middle Name,Recipient Last Name (Surname),Recipient Suffix,Recipient Country,Recipient Address Line 1,Recipient Address Line 2,Recipient City/Town,Recipient State/Province/Territory,Recipient ZIP/Postal Code,Office Code,Form Account Number,2nd TIN Notice,'
    || case when p_form = 'NEC' then 'Box 1 - Nonemployee compensation,Box 2 - Direct sales,Box 3 - Excess golden parachute payments,Box 4 - Federal income tax withheld' else 'Box 1 - Rents,Box 6 - Medical and health care payments' end;
  select head || chr(13) || chr(10) || string_agg(concat_ws(',', '1099-' || p_form, p_year::text, 'EIN', left(f.ein, 2) || '-' || right(f.ein, 7), 'B', _csv(left(regexp_replace(f.legal_name, '[^A-Za-z0-9 #()&''-]', ' ', 'g'), 40)), '', '', '', '', '', 'US',
             _csv(left(regexp_replace(f.street, '[^A-Za-z0-9 /-]', '', 'g'), 35)), _csv(left(regexp_replace(coalesce(f.street2, ''), '[^A-Za-z0-9 /-]', '', 'g'), 35)), f.city, f.state, f.zip, 'D', f.contact_phone, upper(tin_type), case when tin_type = 'ein' then left(num, 2) || '-' || right(num, 7) else left(num, 3) || '-' || substr(num, 4, 2) || '-' || right(num, 4) end,
             case when tin_type = 'ein' then 'B' else 'I' end, case when tin_type = 'ein' then _csv(left(regexp_replace(coalesce(c ->> 'business', name), '[^A-Za-z0-9 #()&''-]', ' ', 'g'), 40)) else '' end, '', case when tin_type <> 'ein' then left(c ->> 'first', 20) else '' end, case when tin_type <> 'ein' then left(coalesce(c ->> 'middle', ''), 20) else '' end, case when tin_type <> 'ein' then left(c ->> 'last', 20) else '' end,
             case when tin_type <> 'ein' then coalesce(c ->> 'suffix', '') else '' end, 'US', _csv(left(regexp_replace(c ->> 'street', '[^A-Za-z0-9 /-]', '', 'g'), 35)), _csv(left(regexp_replace(coalesce(c ->> 'street2', ''), '[^A-Za-z0-9 /-]', '', 'g'), 35)), _csv(c ->> 'city'), upper(c ->> 'state'), _digits(c ->> 'zip'), '', left(vendor_key, 20), 'N',
             case when p_form = 'NEC' then to_char(nec, 'FM999999990.00') || ',N,,0.00' else to_char(rent, 'FM999999990.00') || ',' || to_char(medical, 'FM999999990.00') end), chr(13) || chr(10) order by k) || chr(13) || chr(10),
         count(*), sum(case when p_form = 'NEC' then nec else rent + medical end) into txt, n, total from nr_ where stop is null and k > (coalesce(p_part, 1) - 1) * 100 and k <= coalesce(p_part, 1) * 100;
  return _log_file('1099', src, '1099-' || lower(p_form) || '-' || p_year || case when parts > 1 then '-part-' || p_part else '' end || '.csv', txt, n, total, left_, p_again)
    || jsonb_build_object('parts', parts, 'part', coalesce(p_part, 1), 'note', 'Download the IRS''s own template for this form and year from IRIS, paste these rows under its headings, check them, and upload it yourself. The IRS takes up to 100 at a time.');
end $$;

-- ===== 941: figures to copy onto the form. No one's number is in it. =====
create function form_941(p_year int, p_quarter int) returns jsonb language plpgsql stable security definer set search_path = public set jit = off set statement_timeout = '30s' as $$
declare d1 date; d2 date; m date; w record; q numeric; five_e numeric; six numeric; act numeric;
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  if p_quarter is null or p_quarter not between 1 and 4 or p_year is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a year and a quarter from 1 to 4.'); end if;
  d1 := make_date(p_year, p_quarter * 3 - 2, 1); d2 := (d1 + interval '3 months')::date; m := (d1 + interval '2 months')::date;
  with ln as materialized (select l.*, r.pay_date from pay_run_lines l join pay_runs r on r.id = l.run where r.status = 'Released' and r.pay_date >= d1 and r.pay_date < d2
                             and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided'))
  select count(distinct person) filter (where pay_date >= m) as people,
         coalesce(sum(l.amount) filter (where l.kind = 'earning' and e.federal_taxable is distinct from false), 0) - coalesce(sum(l.amount) filter (where (l.kind = 'deduction' and d.reduces_federal) or l.code = 'TRS'), 0) as wages,
         coalesce(sum(l.amount) filter (where l.code = 'FIT'), 0) as fit, coalesce(sum((l.inputs ->> 'ss_wage')::numeric) filter (where l.code = 'SS'), 0) as ssw, coalesce(sum(l.amount) filter (where l.code in ('SS', 'SS_ER')), 0) as ss,
         coalesce(sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'MED'), 0) as mw, coalesce(sum(l.amount) filter (where l.code in ('MED', 'MED_ER')), 0) as med,
         coalesce(sum((l.inputs ->> 'addl_wage')::numeric) filter (where l.code = 'MED'), 0) as aw,
         (select coalesce(jsonb_agg(jsonb_build_object('day', x.pay_date, 'amount', x.t) order by x.pay_date), '[]') from (select pay_date, sum(amount) as t from ln where code in ('FIT', 'SS', 'SS_ER', 'MED', 'MED_ER') group by 1 having sum(amount) <> 0) x) as days
    into w from ln l left join earning_codes e on e.code = l.code left join deduction_codes d on d.code = l.code;
  five_e := round(w.ssw * 0.124, 2) + round(w.mw * 0.029, 2) + round(w.aw * 0.009, 2); six := w.fit + five_e; act := w.fit + w.ss + w.med;
  return jsonb_build_object('allowed', true, 'year', p_year, 'quarter', p_quarter, 'from', d1, 'to', d2 - 1, 'due', (d2 + interval '1 month')::date - 1, 'lines', jsonb_build_array(
      jsonb_build_array('1', 'People paid in the quarter''s last month', w.people, null), jsonb_build_array('2', 'Wages and other pay', null, w.wages), jsonb_build_array('3', 'Federal income tax withheld', null, w.fit),
      jsonb_build_array('5a', 'Social Security wages', w.ssw, round(w.ssw * 0.124, 2)), jsonb_build_array('5c', 'Medicare wages', w.mw, round(w.mw * 0.029, 2)), jsonb_build_array('5d', 'Wages over the Additional Medicare amount', w.aw, round(w.aw * 0.009, 2)),
      jsonb_build_array('5e', 'Social Security and Medicare', null, five_e), jsonb_build_array('6', 'Total before adjustments', null, six), jsonb_build_array('7', 'Fractions of cents', null, act - six), jsonb_build_array('10', 'Total after adjustments', null, act), jsonb_build_array('12', 'Total tax', null, act)),
    'days', w.days, 'runs', (select count(*) from pay_runs r where r.status = 'Released' and r.pay_date >= d1 and r.pay_date < d2),
    'waiting', (select count(*) from pay_runs r where r.status <> 'Released' and r.pay_date >= d1 and r.pay_date < d2),
    'source', 'IRS Instructions for Form 941 (Rev. March 2026)', 'note', 'Line 1 asks for people paid for the pay period that holds the 12th of the last month; check it if you pay more than once a month. The days are what Schedule B asks for. The district signs and files the form itself.');
end $$;

-- Everything a files screen needs at once.
create function number_files_home(p_side text) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not (case when p_side = 'payroll' then payroll_staff() else finance_staff() end) then return jsonb_build_object('allowed', false, 'reason', 'The staff of this office see its files. Ask one of them.'); end if;
  return jsonb_build_object('allowed', true, 'mode', _numbers_mode(), 'stop', _numbers_stop(), 'filing', (select to_jsonb(f) - 'org_id' - 'saved_by' from district_filing f), 'chief', chief_over(current_person_id(), 'payroll') or chief_over(current_person_id(), 'accounts_payable'),
    'files', (select coalesce(jsonb_agg(x), '[]') from (select jsonb_build_object('id', id, 'kind', kind, 'source', source, 'name', name, 'lines', lines, 'total', total, 'left_out', left_out, 'at', made_at, 'by', _payroll_name(made_by), 'again', again_reason, 'sha256', sha256) as x
                 from number_files where case when p_side = 'payroll' then kind not in ('Vendor payments', '1099') else kind in ('Vendor payments', '1099') end order by made_at desc limit 30) q),
    'runs', case when p_side = 'payroll' then (select coalesce(jsonb_agg(x), '[]') from (select jsonb_build_object('id', r.id, 'date', r.pay_date, 'group', r.pay_group, 'deposits', c.n, 'amount', c.t, 'checks', c.k, 'made', (select max(made_at) from number_files f where f.source = r.id)) as x
                   from pay_runs r cross join lateral (select count(*) filter (where method = 'direct_deposit') as n, coalesce(sum(net) filter (where method = 'direct_deposit'), 0) as t, count(*) filter (where method = 'check') as k from paychecks where run = r.id and status = 'Issued') c where r.status = 'Released' order by r.pay_date desc, r.id desc limit 12) q)
             else (select coalesce(jsonb_agg(x), '[]') from (select jsonb_build_object('id', r.id, 'date', r.run_date, 'deposits', c.n, 'amount', c.t, 'checks', c.k, 'made', (select max(made_at) from number_files f where f.source = r.id)) as x
                   from payment_runs r cross join lateral (select count(distinct coalesce(paid_with, id)) filter (where method = 'ach') as n, coalesce(sum(amount) filter (where method = 'ach'), 0) as t, count(distinct coalesce(paid_with, id)) filter (where method = 'check') as k from payments where run = r.id and status = 'Issued') c where r.status = 'Released' order by r.run_date desc, r.id desc limit 12) q) end,
    'untested', case when p_side = 'payroll' then (select count(*) from locked_numbers where kind = 'bank' and person is not null and status in ('Entered', 'Verified') and prenoted_at is null) end);
end $$;

select _hand_functions_to_app();
