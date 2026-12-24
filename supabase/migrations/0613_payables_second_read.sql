-- 0613: what a second reader found in vendor payments, full numbers and the files made from them (0605 to 0608).
-- Work order: docs/work-orders/2026-12-23-erp-second-read.md. Each fault has a check in
-- stacks/finance/tests/second_read.test.sql that failed before this file.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0613: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ notes and short accounts
-- A whole number typed into a note, with spaces, dashes or a phone number beside it. Phone numbers and dates are taken out
-- first; then six digits in a row, or seven with spaces, dots or dashes between them, is too many for a note.
create function _long_number(p text) returns boolean language sql immutable set search_path = public as $$
  select t ~ '\d{6,}' or regexp_replace(t, '(?<=\d)[ .-]+(?=\d)', '', 'g') ~ '\d{7,}'
    from (select regexp_replace(regexp_replace(coalesce(p, ''), '(?<!\d)(?:(?:19|20)\d\d-[01]\d-[0-3]\d|[01]?\d[/.-][0-3]?\d[/.-](?:19|20)\d\d)(?!\d)', ' x ', 'g'),
                                '(?<!\d[ ,.-]*)(?:(?:\+?1[ .-]?)?\(\d{3}\)[ ./-]?|(?:(?:\+?1[ .-])?\d{3}[ ./-])?)\d{3}[ .-]\d{4}(?![ .-]?\d)', ' x ', 'g') as t) z
$$;
-- A bill's number as a person reads it: letters and digits, whatever the spaces, dashes and case.
create function _bill_no(p text) returns text language sql immutable set search_path = public as $$ select upper(regexp_replace(coalesce(p, ''), '[^A-Za-z0-9]', '', 'g')) $$;
-- The end of an account number to show. A very short account would be shown whole, so only its last two digits are.
create function _account_end(p text) returns text language sql immutable set search_path = public as $$
  select case when length(p) < 7 then lpad(right(p, 2), 4, '0') else right(p, 4) end
$$;

-- ------------------------------------------------------------------ an account that starts later
-- 'Scheduled': verified, and used from its own start date. The one before it stays until then.
alter table locked_numbers drop constraint locked_numbers_status_check;
alter table locked_numbers add constraint locked_numbers_status_check check (status in ('Entered', 'Verified', 'Scheduled', 'Replaced', 'Erased'));
drop index locked_numbers_person; drop index locked_numbers_vendor; drop index locked_numbers_tag;
create unique index locked_numbers_person on locked_numbers (org_id, person, kind, status) where person is not null and status in ('Entered', 'Verified', 'Scheduled');
create unique index locked_numbers_vendor on locked_numbers (org_id, vendor, kind, status) where vendor is not null and status in ('Entered', 'Verified', 'Scheduled');
create index locked_numbers_tag on locked_numbers (org_id, kind, tag) where status in ('Entered', 'Verified', 'Scheduled');
create index deposit_elections_person on deposit_elections (org_id, person, effective desc, entered_at desc);

-- Once its day has come, a scheduled account is the verified one, and the one before it is wiped.
create function _numbers_started() returns void language plpgsql security definer set search_path = public as $$
declare r record;
begin
  for r in select s.id, v.id as old from locked_numbers s left join locked_numbers v on v.org_id = s.org_id and v.person = s.person and v.kind = s.kind and v.status = 'Verified'
            where s.status = 'Scheduled' and s.effective <= current_date loop
    if r.old is not null then perform _wipe_number(r.old, 'Replaced'); end if;
    update locked_numbers set status = 'Verified' where id = r.id;
  end loop;
end $$;

-- ------------------------------------------------------------------ which number may be used
-- A person's account on a day: verified, started, and still the one their newest deposit election names.
-- Whether a deposit choice belonged to a full number that was replaced or erased after the choice was made. Such a
-- choice no longer counts: pay goes where it went before that day, not to a check.
create function _election_gone(p_person uuid, p_last4 text, p_made timestamptz) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from locked_numbers l where l.person = p_person and l.kind = 'bank' and l.last4 = p_last4 and l.status in ('Replaced', 'Erased') and l.ended_at >= p_made)
     and not exists (select 1 from locked_numbers l where l.person = p_person and l.kind = 'bank' and l.last4 = p_last4 and l.status in ('Verified', 'Scheduled')) $$;
create function _banks_in_force(p_day date, p_people uuid[] default null) returns table (person uuid, id bigint, last4 text, account_type text, why text) language sql stable security definer set search_path = public as $$
  select distinct on (n.person) n.person, n.id, n.last4, n.account_type,
         case when e.last4 is not null and e.last4 <> n.last4 then format('Their deposit was changed to an account ending %s, and only its last four digits are on file. Enter and verify the full account.', e.last4) end
    from locked_numbers n
    left join lateral (select d.last4 from deposit_elections d where d.org_id = n.org_id and d.person = n.person and d.effective <= greatest(p_day, current_date) and not _election_gone(d.person, d.last4, d.entered_at) order by d.effective desc, d.entered_at desc limit 1) e on true
   where n.kind = 'bank' and n.person is not null and n.status in ('Verified', 'Scheduled') and n.effective <= greatest(p_day, current_date) and (p_people is null or n.person = any (p_people))
   order by n.person, n.effective desc, (n.status = 'Scheduled') desc
$$;
-- A vendor's bank or tax number: used only while it is the one the vendor file has, verified. why is empty when it may be used.
create function _vendor_sealed(p_kind text, p_vendors uuid[] default null) returns table (vendor uuid, id bigint, last4 text, account_type text, tin_type text, why text) language sql stable security definer set search_path = public as $$
  select distinct on (z.vendor) z.vendor, z.id, z.last4, z.account_type, z.tin_type, z.why from (
    select n.vendor, n.id, n.last4, n.account_type, n.tin_type, n.status,
           case when n.status = 'Entered' then 'The full number waits for a second person to verify it.'
                when p_kind = 'bank' and d.id is null then 'The vendor''s bank details changed and wait to be verified.'
                when p_kind = 'bank' and (d.id is distinct from n.vendor_detail or d.last4 <> n.last4) then format('The vendor file has an account ending %s, and only its last four digits are on file. Enter and verify the full account.', d.last4)
                when p_kind = 'tax' and w.tax_id_last4 <> n.last4 then format('The W-9 on file has a tax ID ending %s, and only its last four digits are on file. Enter and verify the full number.', w.tax_id_last4)
                when p_kind = 'tax' and exists (select 1 from locked_numbers e where e.vendor = n.vendor and e.kind = 'tax' and e.status = 'Entered' and e.id > n.id) then 'A new tax number waits for a second person to verify it.' end as why
      from locked_numbers n left join vendor_bank_details d on p_kind = 'bank' and d.vendor = n.vendor and d.status = 'Verified'
      left join vendor_compliance w on p_kind = 'tax' and w.vendor = n.vendor and w.kind = 'w9'
     where n.kind = p_kind and n.vendor is not null and n.status in ('Entered', 'Verified') and (p_vendors is null or n.vendor = any (p_vendors))) z
   order by z.vendor, (z.why is null) desc, (z.status = 'Entered') desc
$$;
-- Open exactly these rows, and no others.
create function _open_rows(p_ids bigint[]) returns table (owner uuid, d jsonb) language plpgsql stable security definer set search_path = public as $$
declare k text := _numbers_key(); loose boolean := _numbers_mode() = 'made-up'; r record; x jsonb;
begin
  for r in select n.id, coalesce(n.person, n.vendor) as who, n.cipher from locked_numbers n where n.id = any (p_ids) and n.cipher is not null loop
    x := extensions.pgp_sym_decrypt(r.cipher, k)::jsonb;
    if not loose and (x ->> 'o')::uuid is distinct from r.who then raise exception 'numbers_moved' using hint = 'A sealed number is on the wrong record. Nothing was made; tell whoever looks after security.'; end if;
    owner := r.who; d := x -> 'd'; return next;
  end loop;
end $$;

-- A paycheck goes by deposit only to an account that may be used on its pay date.
create or replace function _paycheck_method() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if new.method = 'check' and new.net > 0 and exists (select 1 from locked_numbers n
       where n.org_id = new.org_id and n.person = new.person and n.kind = 'bank' and n.status in ('Verified', 'Scheduled') and n.effective <= new.pay_date
         and n.last4 = coalesce((select d.last4 from deposit_elections d where d.org_id = n.org_id and d.person = n.person and d.effective <= new.pay_date and not _election_gone(d.person, d.last4, d.entered_at) order by d.effective desc, d.entered_at desc limit 1), n.last4)) then
    new.method := 'direct_deposit';
  end if;
  return new;
end $$;

-- ------------------------------------------------------------------ the older four-digit forms and the sealed number, in step
-- Verifying the last four on the older form lifted the hold and left the full number unverified, or the old one in use.
create function _sealed_waits(p_vendor uuid, p_kind text, p_last4 text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(current_setting('k12.sealed_verify', true), '') <> 'on' and _numbers_stop() is null
     and exists (select 1 from locked_numbers n where n.vendor = p_vendor and n.kind = p_kind and n.status = 'Entered' and n.last4 = p_last4)
$$;
select pg_temp.swap('verify_vendor_bank_details(text, text)', '  if coalesce(trim(p_how_confirmed), '''') = '''' then',
$x$  if _sealed_waits(d.vendor, 'bank', d.last4) then
    return refuse('procurement.vendor.bank.verify', 'The full account was entered too, and it is verified together with these four digits. Open Full account and tax ID, and verify it there.', p_vendor_key);
  end if;
  if coalesce(trim(p_how_confirmed), '') = '' then$x$);
select pg_temp.swap('verify_vendor_compliance(text, text)', '  update vendor_compliance set verified_by',
$x$  if p_kind = 'w9' and _sealed_waits(c.vendor, 'tax', c.tax_id_last4) then
    return refuse('procurement.vendor.compliance', 'The full tax ID was entered too, and it is verified together with this W-9. Open Full account and tax ID, and type it again there.', p_vendor_key);
  end if;
  update vendor_compliance set verified_by$x$);

create or replace function _vendor_number_follows() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if tg_op = 'INSERT' then perform _wipe_number(n.id, 'Replaced') from locked_numbers n where n.vendor = new.vendor and n.kind = 'bank' and n.status = 'Entered'; end if;
  -- once these details are verified, a full number that belongs to older ones is finished
  if new.status = 'Verified' then perform _wipe_number(n.id, 'Replaced') from locked_numbers n where n.vendor = new.vendor and n.kind = 'bank' and n.status = 'Verified' and n.vendor_detail is distinct from new.id; end if;
  return new;
end $$;
drop trigger vendor_number_follows on vendor_bank_details;
create trigger vendor_number_follows after insert or update of status on vendor_bank_details for each row execute function _vendor_number_follows();
create function _vendor_tax_follows() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' or new.kind <> 'w9' or new.tax_id_last4 is null then return new; end if;
  perform _wipe_number(n.id, 'Replaced') from locked_numbers n where n.vendor = new.vendor and n.kind = 'tax' and n.last4 <> new.tax_id_last4
     and (n.status = 'Entered' or n.status = 'Verified' and new.verified_by is not null);
  return new;
end $$;
create trigger vendor_tax_follows after insert or update on vendor_compliance for each row execute function _vendor_tax_follows();

-- ------------------------------------------------------------------ entering, verifying and showing
-- Whose number this also is: told only to the person who is about to verify it, and only among staff or among vendors.
create or replace function _number_twin(p_id bigint) returns text language sql stable security definer set search_path = public as $$
  select case when count(*) = 0 then null when min(n.kind) = 'bank' then 'This account is also on file for ' || string_agg(coalesce(p.full_name, v.name), ', ') || '. That is fine for a couple; otherwise call before you verify it.'
              else 'This number is also on file for ' || string_agg(coalesce(p.full_name, v.name), ', ') || '. One of them is wrong.' end
    from locked_numbers m join locked_numbers n on n.org_id = m.org_id and n.kind = m.kind and n.tag = m.tag and n.id <> m.id and n.status in ('Entered', 'Verified', 'Scheduled')
         and (n.person is null) = (m.person is null) and coalesce(n.person, n.vendor) <> coalesce(m.person, m.vendor)
    left join people p on p.id = n.person left join records v on v.id = n.vendor where m.id = p_id
$$;
drop function _numbers_of(text, uuid);
create function _numbers_of(p_side text, p_owner uuid, p_office boolean default false) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('kind', n.kind, 'type', n.tin_type, 'last4', n.last4, 'bank', n.bank_name, 'account_type', n.account_type,
           'status', case when n.status = 'Scheduled' then 'Verified' else n.status end, 'starts', case when n.status = 'Scheduled' then n.effective end, 'effective', n.effective,
           'entered_by', _payroll_name(n.entered_by), 'entered_at', n.entered_at, 'mine', n.entered_by = current_person_id(), 'verified_by', _payroll_name(n.verified_by), 'verified_at', n.verified_at,
           'note', case when p_office and n.status = 'Entered' and n.entered_by is distinct from current_person_id() then _number_twin(n.id)
                        when p_office and n.status = 'Verified' and p_side = 'vendor' and n.kind <> 'facts' then (select s.why from _vendor_sealed(n.kind, array[n.vendor]) s where s.id = n.id)
                        when p_office and n.status = 'Verified' and n.kind = 'bank' then (select s.why from _banks_in_force(current_date, array[n.person]) s where s.id = n.id) end)
           order by n.kind, n.status = 'Scheduled', n.status), '[]')
    from locked_numbers n where n.status in ('Entered', 'Verified', 'Scheduled') and case when p_side = 'person' then n.person = p_owner else n.vendor = p_owner end
$$;
select pg_temp.swap('numbers_for(text, text)', '_numbers_of(p_side, o)', '_numbers_of(p_side, o, true)');

-- Five new numbers a day for one person or vendor is a mistake or a guess, not a correction.
create function _too_many_saves(p_owner uuid, p_kind text) returns text language sql stable security definer set search_path = public as $$
  select case when count(*) >= 5 then 'That has been entered five times in the last day. Check it against the paper, and try again tomorrow or ask the office to enter it.' end
    from locked_numbers where coalesce(person, vendor) = p_owner and kind = p_kind and entered_by = current_person_id() and entered_at > now() - interval '1 day'
$$;
select pg_temp.swap('save_my_number(text, jsonb)', '  if why is not null then return refuse(', '  why := coalesce(why, _too_many_saves(me, p_kind));
  if why is not null then return refuse(');
select pg_temp.swap('save_number_for(text, text, text, jsonb)', '  if why is not null then return refuse(', '  why := coalesce(why, case when p_side = ''vendor'' and p_kind = ''bank'' and nullif(p_data ->> ''effective'', '''')::date > current_date then ''A vendor''''s new account is used as soon as a second person verifies it. Enter it on the day it starts.'' end, _too_many_saves(o, p_kind));
  if why is not null then return refuse(');
select pg_temp.swap('save_number_for(text, text, text, jsonb)', 'right(clean ->> ''account'', 4)', '_account_end(clean ->> ''account'')');
select pg_temp.swap('save_number_for(text, text, text, jsonb)', ' ''note'', _number_twin(n),', '');
select pg_temp.swap('_keep_number(text, uuid, text, text, jsonb, jsonb)', 'right(coalesce(p_clean ->> ''number'', p_clean ->> ''account''), 4)', 'coalesce(right(p_clean ->> ''number'', 4), _account_end(p_clean ->> ''account''))');
select pg_temp.swap('verify_number_for(text, text, text, jsonb, text)', '  if p_side = ''vendor'' and p_kind = ''bank'' then', '  perform set_config(''k12.sealed_verify'', ''on'', true);
  if p_side = ''vendor'' and p_kind = ''bank'' then');
select pg_temp.swap('verify_number_for(text, text, text, jsonb, text)', '  perform _number_verified(', '  perform set_config(''k12.sealed_verify'', '''', true);
  perform _number_verified(');
select pg_temp.swap('verify_number_for(text, text, text, jsonb, text)', 'coalesce(p_how, '''') ~ ''\d{6,}'' and p_how !~ ''\d{3}-\d{3}-\d{4}''', '_long_number(p_how)');
select pg_temp.swap('verify_number_for(text, text, text, jsonb, text)', $x$ then return r; end if;$x$, $x$ then perform set_config('k12.sealed_verify', '', true); return r; end if;$x$, 2);

create or replace function _number_verified(p_id bigint, p_how text) returns void language plpgsql security definer set search_path = public as $$
declare n locked_numbers; later boolean; r record;
begin
  perform _numbers_started();
  select * into n from locked_numbers where id = p_id;
  later := n.person is not null and n.kind = 'bank' and n.effective > current_date
           and exists (select 1 from locked_numbers where org_id = n.org_id and person = n.person and kind = 'bank' and status = 'Verified');
  -- the one before it goes now, unless this one starts later; one that was waiting to start is replaced either way
  for r in select * from locked_numbers where org_id = n.org_id and kind = n.kind and id <> n.id and coalesce(person, vendor) = coalesce(n.person, n.vendor)
              and (status = 'Scheduled' or status = 'Verified' and not later) loop
    perform _wipe_number(r.id, 'Replaced');
  end loop;
  update locked_numbers set status = case when later then 'Scheduled' else 'Verified' end, verified_by = current_person_id(), verified_at = now(), how_confirmed = p_how where id = p_id;
  if n.person is not null and n.kind = 'bank' then
    insert into deposit_elections (person, effective, bank_name, last4, entered_by, entered_at) values (n.person, n.effective, n.bank_name, n.last4, n.entered_by, clock_timestamp());
  end if;
end $$;
-- Is this one of the numbers on file? Any that is waiting, in use or about to start.
select pg_temp.swap('check_number(text, text, text, jsonb)', $x$  select id into n from locked_numbers where kind = p_kind and status in ('Entered', 'Verified') and coalesce(person, vendor) = o order by status = 'Verified' desc limit 1;$x$,
$x$  select id into n from locked_numbers where kind = p_kind and status in ('Entered', 'Verified', 'Scheduled') and coalesce(person, vendor) = o order by tag = _number_tag(p_kind, _number_clean(p_kind, p_data)) desc nulls last, status = 'Verified' desc limit 1;$x$);
select pg_temp.swap('erase_number(text, text, text, text)', 'status in (''Entered'', ''Verified'')', 'status in (''Entered'', ''Verified'', ''Scheduled'')');
select pg_temp.swap('erase_number(text, text, text, text)', '  for r in select * from locked_numbers', '  if _long_number(p_reason) then return refuse(''payroll.numbers.erase'', ''That reason holds a long number, and it would stay in the audit log. Say why without the number.''); end if;
  for r in select * from locked_numbers');
-- The list of who lacks one names a vendor whose number no longer matches the vendor file.
select pg_temp.swap('numbers_missing(text, text, text, integer)', 'select who.*, case when exists', 'select who.*, case when p_side = ''vendor'' and p_kind <> ''facts'' then coalesce((select case when x.why like ''The full number waits%'' then ''Waiting to be verified'' when x.why is not null then ''Changed, enter it again'' end from sealed x where x.vendor = who.id), case when not exists (select 1 from sealed x where x.vendor = who.id) then ''Not entered'' end) when exists');
select pg_temp.swap('numbers_missing(text, text, text, integer)', '(with who as (', '(with sealed as materialized (select * from _vendor_sealed(p_kind) where p_side = ''vendor''), who as (');

-- After a change of key the marks that tell whether a typed number matches are made again too.
create or replace function _numbers_rekey(p_org uuid, p_old text, p_new text) returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  with x as (select l.id, l.kind, extensions.pgp_sym_decrypt(l.cipher, p_old) as t from locked_numbers l where l.org_id = p_org and l.cipher is not null)
  update locked_numbers l set cipher = extensions.pgp_sym_encrypt(x.t, p_new, 'cipher-algo=aes256, s2k-mode=1, s2k-digest-algo=sha256, compress-algo=0'),
         tag = case when x.kind <> 'facts' and l.status in ('Entered', 'Verified', 'Scheduled') then encode(extensions.hmac(x.kind || '/' || coalesce(x.t::jsonb #>> '{d,number}', (x.t::jsonb #>> '{d,routing}') || '/' || (x.t::jsonb #>> '{d,account}')), p_new, 'sha256'), 'hex') end
    from x where x.id = l.id;
  get diagnostics n = row_count; return n;
end $$;

-- One rule for a whole number in a note, wherever a note goes beside a number.
select pg_temp.swap('_bank_extra_problem(jsonb)', 'p ->> ''bank_name'' ~ ''\d{6,}''', '_long_number(p ->> ''bank_name'')');
select pg_temp.swap('_bank_extra_problem(jsonb)', 'when coalesce(p ->> ''account_type''', 'when _long_number(p ->> ''note'') then ''That note holds a long number. Leave account numbers out of notes.''
              when coalesce(p ->> ''account_type''');
select pg_temp.swap('enter_vendor_bank_details(text, text, text, text, text)', 'coalesce(p_note, '''') ~ ''\d{6,}'' or coalesce(p_bank_name, '''') ~ ''\d{6,}''', '_long_number(p_note) or _long_number(p_bank_name)');
select pg_temp.swap('verify_vendor_bank_details(text, text)', 'p_how_confirmed ~ ''\d{6,}'' and p_how_confirmed !~ ''\d{3}-\d{3}-\d{4}''', '_long_number(p_how_confirmed)');
select pg_temp.swap('save_vendor_compliance(text, text, text, date, text, text, text)', 'coalesce(p_note, '''') ~ ''\d{2}-?\d{7}|\d{3}-?\d{2}-?\d{4}''', '(coalesce(p_note, '''') ~ ''\d{2}-?\d{7}|\d{3}-?\d{2}-?\d{4}'' or p_kind = ''w9'' and _long_number(p_note))');
create or replace function _vendor_bank_guard() returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if _long_number(new.note) or _long_number(new.how_confirmed) or _long_number(new.bank_name) then
    raise exception 'That looks like an account or routing number. A whole number goes only in the sealed bank form; keep the last four digits in their own field.'
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

-- ------------------------------------------------------------------ what went into which file
create table number_file_items (
  id bigserial primary key, org_id uuid not null default current_org() references organizations(id) on delete cascade,
  file text not null, item text not null, amount numeric(16,2), last4 text,
  returned text check (returned in ('Came back', 'Never uploaded')), returned_by uuid references people(id), returned_at timestamptz,
  foreign key (file) references number_files(id) on delete cascade);
comment on table number_file_items is 'Which payments, paychecks and vendors each file held (0613), so a second file never pays or reports someone twice by accident. No number is in it.';
create index number_file_items_item on number_file_items (org_id, item);
create index number_file_items_file on number_file_items (org_id, file);
select _org_table('number_file_items');
create policy office_reads on number_file_items for select to authenticated using (exists (select 1 from number_files f where f.id = file));
create policy superintendent_reads on number_file_items for select to authenticated using ((select reads_all()));
create trigger legal_hold_guard before delete on number_file_items for each row execute function _legal_hold_guard();

create function _file_holds(p_file text, p_rows jsonb) returns void language sql security definer set search_path = public as $$
  insert into number_file_items (file, item, amount, last4) select p_file, x ->> 'item', (x ->> 'amount')::numeric, x ->> 'last4' from jsonb_array_elements(p_rows) x
$$;
-- The bank file a payment or paycheck is in, unless someone said the money came back.
create function _in_bank_file(p_item text) returns text language sql stable security definer set search_path = public as $$
  select i.file from number_file_items i join number_files f on f.id = i.file where i.item = p_item and i.returned is null and f.kind in ('Vendor payments', 'Direct deposit') order by i.id desc limit 1
$$;
create function _money_returned(p_item text, p_what text) returns void language sql security definer set search_path = public as $$
  -- money that came back settles every file the item was in. A file that was never uploaded sent no one's money, so everything
  -- in that file, and only that one, can go in the next; a file the bank returned something from was uploaded.
  update number_file_items set returned = p_what, returned_by = current_person_id(), returned_at = now()
   where returned is null and case when p_what = 'Never uploaded' then file = _in_bank_file(p_item) and (item = p_item or not exists (select 1 from number_file_items b where b.file = _in_bank_file(p_item) and b.returned = 'Came back'))
                                   else item = p_item end
$$;

-- p_again: empty puts in only what is not in a file yet; a reason makes the whole file over again.
create or replace function make_bank_file(p_source text, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' set jit = off as $$
declare a jsonb; r pay_runs; v payment_runs; rows_ jsonb; left_ jsonb; kind_ text; day date; f district_filing; txt text; act text; out_ jsonb; total numeric; whole boolean := coalesce(trim(p_again), '') <> ''; before int := 0;
begin
  act := case when p_source like 'RUN-%' then 'finance.file.make' else 'payroll.file.make' end;
  a := _file_stop(act, case when act = 'payroll.file.make' then dept_for('payroll') else dept_for('accounts_payable') end);
  if a is not null then return a; end if;
  if _long_number(p_again) then return refuse(act, 'That reason holds a long number, and it would show on this screen. Say why without the number.'); end if;
  select * into f from district_filing;
  if f.bank_routing is null or f.bank_name is null then return refuse(act, 'The district''s bank is not set. The chief over Finance enters the bank''s name and routing number first.'); end if;
  if p_source like 'PR-%' then
    select * into r from pay_runs where id = p_source for update;   -- two people pressing at once make one file
    if r.status is distinct from 'Released' then return refuse(act, 'Only a released pay run has pay to send. Release it first.'); end if;
    kind_ := 'Direct deposit'; day := r.pay_date;
    with sent as materialized (select distinct i.item from number_file_items i join number_files n on n.id = i.file where n.kind = kind_ and n.source = p_source and i.returned is null),
         c as materialized (select k.person, k.net, k.id, s.item is not null as sent, old.id as old_id, _in_bank_file(old.id) as old_file from paychecks k left join sent s on s.item = k.id
                left join paychecks old on old.reissued_as = p_source and old.person = k.person and old.status = 'Voided' and old.method = 'direct_deposit'
               where k.run = p_source and k.status = 'Issued' and k.method = 'direct_deposit' and k.net > 0),
         b as materialized (select * from _banks_in_force(day, (select array_agg(person) from c))),
         n as materialized (select * from _open_rows((select array_agg(b.id) from b where b.why is null))),
         z as (select c.*, p.full_name, w.employee_id, b.account_type, b.last4, n.d,
                      case when c.old_file is not null then format('Their earlier pay, %s, is in file %s, which may already have paid them. Say that the money came back, or that the file was never uploaded, before they are paid again.', c.old_id, c.old_file)
                           when b.why is not null then b.why || ' Or void this paycheck and reissue it as a printed check.'
                           when n.d is null then 'Has no verified account now. Void this paycheck and reissue it as a printed check.' end as why
                 from c join people p on p.id = c.person left join payroll_people w on w.person = c.person left join b on b.person = c.person left join n on n.owner = c.person)
    select jsonb_agg(jsonb_build_object('owner', person, 'sec', 'PPD', 'routing', d ->> 'routing', 'account', d ->> 'account', 'account_type', account_type, 'amount', net, 'code', coalesce(employee_id, id), 'name', full_name, 'item', id, 'last4', last4)) filter (where why is null and (whole or not sent)),
           coalesce(jsonb_agg(jsonb_build_object('name', full_name, 'amount', net, 'why', why) || case when old_file is not null then jsonb_build_object('returned', old_id) else '{}' end) filter (where why is not null and (whole or not sent)), '[]'), count(*) filter (where sent)
      into rows_, left_, before from z;
  elsif p_source like 'RUN-%' then
    select * into v from payment_runs where id = p_source for update;
    if v.status is distinct from 'Released' then return refuse(act, 'Only a released payment run has money to send. Release it first.'); end if;
    kind_ := 'Vendor payments'; day := greatest(v.run_date, current_date);
    with sent as materialized (select distinct i.item from number_file_items i join number_files n on n.id = i.file where n.kind = kind_ and n.source = p_source and i.returned is null),
         g as materialized (select coalesce(y.paid_with, y.id) as id, y.vendor, sum(y.amount) as amount, count(*) as bills, array_agg(_fw(i.invoice_no, 30) order by i.invoice_no) as nos from payments y join invoices i on i.id = y.invoice
                where y.run = p_source and y.method = 'ach' and y.status = 'Issued' group by 1, 2),
         b as materialized (select * from _vendor_sealed('bank', (select array_agg(distinct vendor) from g))),
         n as materialized (select * from _open_rows((select array_agg(b.id) from b where b.why is null))),
         t as (select l.vendor, l.tin_type from _vendor_sealed('tax', (select array_agg(distinct vendor) from g)) l),
         z as (select g.*, w.name, b.account_type, b.last4, n.d, s.item is not null as sent, exists (select 1 from t where t.vendor = g.vendor and t.tin_type in ('ssn', 'itin')) as person,
                      case when vp.payment_hold is not null then format('Payments to them are on hold: %s', vp.payment_hold)
                           when b.id is null then 'The full account is not entered and verified. Enter it on the Vendors screen, or void the payment and send a check.'
                           when b.why is not null then b.why || ' Or void the payment and send a check.' end as why
                 from g join records w on w.id = g.vendor left join vendor_profiles vp on vp.vendor = g.vendor left join b on b.vendor = g.vendor left join n on n.owner = g.vendor left join sent s on s.item = g.id)
    select jsonb_agg(jsonb_build_object('owner', vendor, 'sec', case when person then 'PPD' else 'CCD' end, 'routing', d ->> 'routing', 'account', d ->> 'account', 'account_type', account_type, 'amount', amount, 'code', id, 'name', name, 'item', id, 'last4', last4,
             'info', case when bills = 1 then 'RMR*IV*' || trim(nos[1]) || '**' || to_char(amount, 'FM9999999990.00') || '\' else 'NTE*ZZZ*INVOICES ' || trim(left((select string_agg(trim(x), ', ') from unnest(nos) x), 54)) || '\' end)) filter (where why is null and (whole or not sent)),
           coalesce(jsonb_agg(jsonb_build_object('name', name, 'amount', amount, 'why', why)) filter (where why is not null and (whole or not sent)), '[]'), count(*) filter (where sent)
      into rows_, left_, before from z;
  elsif p_source = 'test' then
    perform _numbers_started();
    kind_ := 'Test deposit'; day := current_date + 1; left_ := '[]';
    with l as materialized (select distinct on (l.person) l.person, l.id, l.account_type, l.last4 from locked_numbers l where l.kind = 'bank' and l.person is not null and l.status in ('Entered', 'Verified', 'Scheduled') and l.prenoted_at is null order by l.person, l.id desc)
    select jsonb_agg(jsonb_build_object('owner', n.owner, 'sec', 'PPD', 'routing', n.d ->> 'routing', 'account', n.d ->> 'account', 'account_type', l.account_type, 'amount', 0, 'code', w.employee_id, 'name', p.full_name, 'item', 'test ' || l.id, 'last4', l.last4))
      into rows_ from _open_rows((select array_agg(l.id) from l)) n join l on l.person = n.owner join people p on p.id = n.owner left join payroll_people w on w.person = n.owner;
    p_again := coalesce(p_again, 'New accounts only');
  else return refuse(act, 'Choose a pay run, a payment run or the test of new accounts. Nothing was made.'); end if;
  if rows_ is null and before > 0 and not whole then
    return refuse(act, case when jsonb_array_length(left_) > 0 then 'Everyone who can be paid is in a file already. The rest still need what is listed.' else _made_before(kind_, p_source) end) || jsonb_build_object('left_out', left_) || (case when jsonb_array_length(left_) = 0 then '{"again": true}' else '{}' end)::jsonb;
  end if;
  if rows_ is null then return refuse(act, case when jsonb_array_length(left_) > 0 then 'No one in it has a full, verified account, so there is nothing to send. Enter and verify them first.' when p_source = 'test' then 'Every account on file has already been tested. There is nothing new to send.' else 'Everyone in it is paid by check. There is nothing to send to the bank.' end) || jsonb_build_object('left_out', left_); end if;
  begin
    txt := _ach_file(rows_, day, case kind_ when 'Direct deposit' then 'PAYROLL' when 'Vendor payments' then 'PAYMENT' else 'TEST' end);
  exception when others then if sqlerrm <> 'file_amount' then raise; end if; return refuse(act, 'One payment is too large for a bank file, which holds up to $99,999,999.99. Pay it another way.'); end;
  if p_source = 'test' then update locked_numbers set prenoted_at = now() where id in (select substr(x ->> 'item', 6)::bigint from jsonb_array_elements(rows_) x); end if;
  select sum((x ->> 'amount')::numeric) into total from jsonb_array_elements(rows_) x;
  out_ := _log_file(kind_, p_source, lower(regexp_replace(kind_, ' ', '-', 'g')) || '-' || lower(p_source) || '-' || to_char(day, 'YYYY-MM-DD') || coalesce((select '-' || count(*) + 1 from number_files where kind = kind_ and source = p_source having count(*) > 0), '') || '.ach', txt, jsonb_array_length(rows_), total, left_, p_again);
  perform _file_holds(out_ ->> 'id', rows_);
  return out_ || jsonb_build_object('date', day, 'before', case when whole then 0 else before end, 'note', nullif(concat_ws(' ', _bank_day_note(day),
    case when whole and before > 0 then 'This is the whole file again. Upload it only if the bank never took the earlier one, or everyone in both is paid twice.'
         when before > 0 then 'It has only what was not in an earlier file, so upload both.' end), ''));
end $$;

-- A voided direct deposit that was in a file: someone says what became of the money before the person is paid again.
create function say_deposit_returned(p_paycheck text, p_what text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('payroll.file.make', dept_for('payroll')); c paychecks;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from paychecks where id = p_paycheck for update;
  if c.id is null or c.status <> 'Voided' or _in_bank_file(p_paycheck) is null then return refuse('payroll.file.make', 'That paycheck is not a voided one that went into a bank file. Look at the list again.'); end if;
  if coalesce(p_what, '') not in ('Came back', 'Never uploaded') then return refuse('payroll.file.make', 'Say whether the bank sent the money back or the file was never uploaded. If neither is true, the person was paid.'); end if;
  if c.person = current_person_id() then return refuse('payroll.file.make', 'That is your own pay. Someone else in Payroll answers for it.'); end if;
  perform write_audit('payroll.file.make', 'Allowed', format('%s in %s: %s', p_paycheck, _in_bank_file(p_paycheck), p_what));
  perform _money_returned(p_paycheck, p_what);
  return a;
end $$;

-- Voiding a payment that is in a bank file: the money may have gone already.
do $$
declare def text := replace(pg_get_functiondef('void_payment(text, text)'::regprocedure), E'\r', ''); s text[]; i int; n int;
begin
  s := array['void_payment(p_payment text, p_reason text)', 'void_payment(p_payment text, p_reason text, p_returned text DEFAULT NULL::text)',
    '  select * into p from payments where id = p_payment for update;', '  -- every bill on the check is locked in one order, so two people voiding two of them wait for each other
  perform 1 from payments where id in (select id from _payment_group(p_payment)) order by id for update;
  select * into p from payments where id = p_payment for update;',
    '  -- Cleared on a reconciliation someone signed:', '  if p.method = ''ach'' and _in_bank_file(coalesce(p.paid_with, p.id)) is not null then
    if coalesce(p_returned, '''') not in (''Came back'', ''Never uploaded'') then
      return refuse(''finance.payment.void'', format(''%s is in bank file %s, so the vendor may already have the money. Say that the bank sent it back, or that the file was never uploaded.'', p_payment, _in_bank_file(coalesce(p.paid_with, p.id))), p_payment) || ''{"ask": "returned"}'';
    end if;
    if p_returned = ''Never uploaded'' and (select count(distinct x.file) from number_file_items x where x.item = coalesce(p.paid_with, p.id) and x.returned is null) > 1 then
      perform _money_returned(coalesce(p.paid_with, p.id), p_returned);
      return refuse(''finance.payment.void'', format(''Noted. %s is also in bank file %s, made before that one. Say what happened to that file too.'', p_payment, _in_bank_file(coalesce(p.paid_with, p.id))), p_payment) || ''{"ask": "returned"}'';
    end if;
  end if;

  -- Cleared on a reconciliation someone signed:',
    '  for q in select * from _payment_group(p_payment) loop', '  if p_returned in (''Came back'', ''Never uploaded'') then perform _money_returned(coalesce(p.paid_with, p.id), p_returned); end if;
  for q in select * from _payment_group(p_payment) loop',
    'then format('', %s bills'', cardinality(bills)) else '''' end, trim(p_reason))', 'then format('', %s bills'', cardinality(bills)) else '''' end, concat_ws(''; bank file: '', trim(p_reason), p_returned))'];
  for i in 1 .. cardinality(s) / 2 loop
    n := (length(def) - length(replace(def, s[2 * i - 1], ''))) / length(s[2 * i - 1]);
    if n <> 1 then raise exception '0613: void_payment changed (found % of "%")', n, left(s[2 * i - 1], 60); end if;
    def := replace(def, s[2 * i - 1], s[2 * i]);
  end loop;
  drop function void_payment(text, text);
  execute def;
end $$;

-- ------------------------------------------------------------------ 1099 and W-2
-- A vendor finance's own Manager may make files for, not a Manager of any department.
select pg_temp.swap('set_tax_form_object(text, text)', 'authorize(''finance.file.make'')', 'authorize(''finance.file.make'', dept_for(''accounts_payable''))');
select pg_temp.swap('choose_vendor_tax_form(text, integer, text, text)', 'authorize(''finance.file.make'')', 'authorize(''finance.file.make'', dept_for(''accounts_payable''))');
-- 'Ready' only when the sealed number is the one on the W-9.
select pg_temp.swap('_vendor_tax_rows(integer)', $x$left join lateral (select l.last4, l.tin_type, l.status from locked_numbers l where l.vendor = b.vendor and l.kind = 'tax' and l.status in ('Entered', 'Verified') order by l.status = 'Verified' desc limit 1) n on true)$x$,
  $x$left join (select l.vendor, l.last4, l.tin_type, case when l.why is null then 'Verified' else 'Entered' end as status from _vendor_sealed('tax') l) n on n.vendor = b.vendor)$x$);

-- Each part holds up to 100 vendors not in a part yet, and remembers them, so no one is in two parts or none. p_part empty:
-- the next one. A part that was made is made again, with the same vendors, for a reason.
do $$
declare def text := replace(pg_get_functiondef('make_1099_file(integer, text, integer, text)'::regprocedure), E'\r', ''); s text[]; i int; n int;
begin
  s := array['p_part integer DEFAULT 1', 'p_part integer DEFAULT NULL::integer',
    'parts int; src text := p_year || '' '' || p_form || '' '' || coalesce(p_part, 1); head text;', 'parts int; src text; head text; made int; more int; again boolean := coalesce(trim(p_again), '''') <> ''''; rows_ jsonb;',
    '_file_stop(''finance.file.make'', null)', '_file_stop(''finance.file.make'', dept_for(''accounts_payable''))',
    '  bad := _made_before(''1099'', src);
  if bad is not null and coalesce(trim(p_again), '''') = '''' then return refuse(''finance.file.make'', bad) || ''{"again": true}''; end if;',
    '  if _long_number(p_again) then return refuse(''finance.file.make'', ''That reason holds a long number, and it would show on this screen. Say why without the number.''); end if;
  perform pg_advisory_xact_lock(hashtext(''1099/'' || current_org() || p_year || p_form));
  select count(distinct source) into made from number_files where kind = ''1099'' and source like p_year || '' '' || p_form || '' %'';
  if p_part is not null and p_part not between 1 and made + 1 then return refuse(''finance.file.make'', format(''There is no part %s yet. Make the parts in order; the next one is part %s.'', p_part, made + 1)); end if;',
    ', 0::bigint as k from r left join t on t.owner = r.vendor',
    ', 0::bigint as k, (select max(split_part(nf.source, '' '', 3)::int) from number_file_items i join number_files nf on nf.id = i.file where nf.kind = ''1099'' and nf.source like p_year || '' '' || p_form || '' %'' and i.item = r.vendor::text) as part from r left join t on t.owner = r.vendor',
    't as (select * from _open_numbers(''tax'', ''vendor'', (select array_agg(vendor) from r))),', 't as (select o.*, ''Verified'' as status from _open_rows((select array_agg(l.id) from _vendor_sealed(''tax'', (select array_agg(vendor) from r)) l where l.why is null)) o),',
    'from nr_ where stop is null) q where q.vendor = nr_.vendor;', 'from nr_ where stop is null and part is null) q where q.vendor = nr_.vendor;
  select count(*) into more from nr_ where stop is null and part is null;
  -- nothing new, and one part: whoever asks means that one again
  if p_part is null then p_part := case when more = 0 and made = 1 then 1 else made + 1 end; end if;
  if more = 0 and p_part > made and made > 0 then return refuse(''finance.file.make'', format(''Every vendor who is ready is in one of the %s parts already. To make one again, choose the part.'', made)) || jsonb_build_object(''parts'', made); end if;
  src := p_year || '' '' || p_form || '' '' || p_part;
  if p_part <= made and not again then bad := _made_before(''1099'', src); return refuse(''finance.file.make'', bad) || jsonb_build_object(''again'', true, ''part'', p_part); end if;',
    '  select ceil(count(*) / 100.0)::int into parts from nr_ where stop is null;', '  delete from nr_ where case when p_part <= made then part is distinct from p_part else part is not null or k > 100 end;
  more := case when p_part <= made then more else greatest(more - 100, 0) end; parts := greatest(made, p_part) + ceil(more / 100.0)::int;',
    'if parts = 0 or coalesce(p_part, 1) not between 1 and parts then', 'if not exists (select 1 from nr_ where stop is null) then',
    ' and k > (coalesce(p_part, 1) - 1) * 100 and k <= coalesce(p_part, 1) * 100;', ';',
    'chr(13) || chr(10) order by k)', 'chr(13) || chr(10) order by name, vendor_key)',
    ', f.city, f.state, f.zip,', ', _csv(f.city), f.state, f.zip,',
    'then left(c ->> ''first'', 20) else', 'then _csv(left(_plain(c ->> ''first''), 20)) else',
    'then left(coalesce(c ->> ''middle'', ''''), 20) else', 'then _csv(left(_plain(c ->> ''middle''), 20)) else',
    'then left(c ->> ''last'', 20) else', 'then _csv(left(_plain(c ->> ''last''), 20)) else',
    'then coalesce(c ->> ''suffix'', '''') else', 'then _csv(_plain(c ->> ''suffix'')) else',
    ', left(vendor_key, 20), ''N''', ', _csv(left(vendor_key, 20)), ''N''',
    '  return _log_file(''1099''', '  select jsonb_agg(jsonb_build_object(''item'', vendor, ''amount'', case when p_form = ''NEC'' then nec else rent + medical end, ''last4'', right(num, 4))) into rows_ from nr_ where stop is null;
  a := _log_file(''1099''',
    'txt, n, total, left_, p_again)
    || jsonb_build_object(''parts'', parts, ''part'', coalesce(p_part, 1),', 'txt, n, total, left_, p_again);
  perform _file_holds(a ->> ''id'', rows_);
  return a || jsonb_build_object(''parts'', parts, ''part'', p_part, ''more'', more,'];
  for i in 1 .. cardinality(s) / 2 loop
    n := (length(def) - length(replace(def, s[2 * i - 1], ''))) / length(s[2 * i - 1]);
    if n <> 1 then raise exception '0613: make_1099_file changed (found % of "%")', n, left(s[2 * i - 1], 60); end if;
    def := replace(def, s[2 * i - 1], s[2 * i]);
  end loop;
  drop function make_1099_file(integer, text, integer, text);
  execute def;
end $$;
-- Names as the IRS template takes them: letters, spaces, hyphens and apostrophes.
create function _plain(p text) returns text language sql immutable set search_path = public as $$
  select trim(regexp_replace(regexp_replace(translate(coalesce(p, ''), 'áàâäãåéèêëíìîïóòôöõúùûüñçýÁÀÂÄÃÅÉÈÊËÍÌÎÏÓÒÔÖÕÚÙÛÜÑÇÝ’', 'aaaaaaeeeeiiiiooooouuuuncyAAAAAAEEEEIIIIOOOOOUUUUNCY'''), '[^A-Za-z0-9 ''-]', ' ', 'g'), ' +', ' ', 'g')) $$;

-- One person whose box 10 or 12 total is below zero stopped everyone's W-2. They are left out and named instead.
select pg_temp.swap('make_w2_file(integer, text)', 'when least(w.wages, w.fit, w.ss_wages, w.ss, w.med_wages, w.med) < 0 then', 'when least(w.wages, w.fit, w.ss_wages, w.ss, w.med_wages, w.med) < 0 or exists (select 1 from jsonb_each_text(w.boxes) q where q.value::numeric < 0) then');
do $$ declare f regprocedure; begin
  foreach f in array array['make_w2_file(integer, text)', 'make_trs_file(text, date, text)']::regprocedure[] loop
    perform pg_temp.swap(f, '  if a is not null then return a; end if;', '  if a is not null then return a; end if;
  if _long_number(p_again) then return refuse(''payroll.file.make'', ''That reason holds a long number, and it would show on this screen. Say why without the number.''); end if;');
  end loop;
end $$;

-- ------------------------------------------------------------------ the files screen, repeating bills and the board report
-- Each run says how many of its payments are in no file yet.
select pg_temp.swap('number_files_home(text)', '''checks'', c.k, ''made'', (select max(made_at) from number_files f where f.source = r.id)) as x
                   from pay_runs r', '''checks'', c.k, ''unsent'', c.u, ''made'', (select max(made_at) from number_files f where f.source = r.id)) as x
                   from pay_runs r');
select pg_temp.swap('number_files_home(text)', '''checks'', c.k, ''made'', (select max(made_at) from number_files f where f.source = r.id)) as x
                   from payment_runs r', '''checks'', c.k, ''unsent'', c.u, ''made'', (select max(made_at) from number_files f where f.source = r.id)) as x
                   from payment_runs r');
select pg_temp.swap('number_files_home(text)', 'count(*) filter (where method = ''check'') as k from paychecks', 'count(*) filter (where method = ''check'') as k, count(*) filter (where method = ''direct_deposit'' and not exists (select 1 from number_file_items i where i.item = paychecks.id and i.returned is null)) as u from paychecks');
select pg_temp.swap('number_files_home(text)', 'count(distinct coalesce(paid_with, id)) filter (where method = ''check'') as k from payments', 'count(distinct coalesce(paid_with, id)) filter (where method = ''check'') as k, count(*) filter (where method = ''ach'' and paid_with is null and not exists (select 1 from number_file_items i where i.item = payments.id and i.returned is null)) as u from payments');
select pg_temp.swap('number_files_home(text)', 'status in (''Entered'', ''Verified'') and prenoted_at is null', 'status in (''Entered'', ''Verified'', ''Scheduled'') and prenoted_at is null');
select pg_temp.swap('vendor_tax_forms(integer, text, text, integer)', 'jsonb_build_object(''id'', id, ''at'', made_at', 'jsonb_build_object(''id'', id, ''form'', split_part(source, '' '', 2), ''part'', split_part(source, '' '', 3), ''at'', made_at');

-- The same amount every month is what a repeating bill is. The same invoice number twice is not.
select pg_temp.swap('enter_repeating_bills(date, jsonb)', $x$and i.repeats is distinct from b.id and i.status <> 'On hold' and i.invoice_date between m - 45 and z + 45
         and (i.amount = amt or (invoice_digits(i.invoice_no) <> '' and invoice_digits(i.invoice_no) = invoice_digits(no_)))) then$x$,
  $x$and i.status <> 'On hold'
         and (i.repeats is distinct from b.id and i.invoice_date between m - 45 and z + 45 and i.amount = amt or i.repeats is null and invoice_digits(i.invoice_no) <> '' and invoice_digits(i.invoice_no) = invoice_digits(no_) or _bill_no(i.invoice_no) = _bill_no(no_))) then$x$);
-- One check for several bills counts once, at its whole amount.
select pg_temp.swap('board_financial_report(date)', 'from payments p join records v on v.id = p.vendor where p.status = ''Issued'' and p.paid_on between m0 and m1 and p.amount >= th)',
  'from (select coalesce(y.paid_with, y.id) as id, min(y.vendor::text)::uuid as vendor, min(y.paid_on) as paid_on, sum(y.amount) as amount from payments y where y.status = ''Issued'' and y.paid_on between m0 and m1 group by 1) p join records v on v.id = p.vendor where p.amount >= th)');

-- ------------------------------------------------------------------ the same bill paid twice, elsewhere
-- A bill brought over from the old system waits on hold until it is confirmed. The vendor's own copy, typed in meanwhile, was
-- not seen as the same bill, and both could be paid. Two people typing one bill at the same moment did not see each other's.
select pg_temp.swap('enter_invoice(text, text, date, numeric, numeric, text, text, text)', 'and status <> ''On hold''', 'and (status <> ''On hold'' or exists (select 1 from carried_over c where c.kind = ''invoice'' and c.ref = invoices.id and c.confirmed_by is null))');
select pg_temp.swap('enter_invoice(text, text, date, numeric, numeric, text, text, text)', '  ev := _publish(''finance.invoice.received''', '  perform pg_advisory_xact_lock(hashtext(''bill/'' || ven));
  ev := _publish(''finance.invoice.received''');
select pg_temp.swap('enter_invoice_lines(text, text, date, numeric, text, jsonb)', 'and status <> ''On hold''', 'and (status <> ''On hold'' or exists (select 1 from carried_over c where c.kind = ''invoice'' and c.ref = invoices.id and c.confirmed_by is null))');
select pg_temp.swap('enter_invoice_lines(text, text, date, numeric, text, jsonb)', '  ev := _publish(''finance.invoice.received''', '  perform pg_advisory_xact_lock(hashtext(''bill/'' || p.vendor));
  ev := _publish(''finance.invoice.received''');
-- Another bill from this vendor with the same number that is not on hold itself.
create function _same_bill(p_invoice text) returns text language sql stable security definer set search_path = public as $$
  select o.id from invoices i join invoices o on o.vendor = i.vendor and o.id <> i.id and o.status <> 'On hold' and invoice_digits(i.invoice_no) <> '' and invoice_digits(o.invoice_no) = invoice_digits(i.invoice_no)
         and (o.amount = i.amount or _bill_no(o.invoice_no) = _bill_no(i.invoice_no))
   where i.id = p_invoice order by o.id limit 1
$$;
select pg_temp.swap('confirm_carried_invoice(text)', '  update invoices set status = ''Ready to pay'' where id = p_invoice;', '  if _same_bill(p_invoice) is not null then
    return refuse(''finance.migration.confirm'', format(''%s has the same number and vendor as %s, which was entered here. Pay one of them: void or hold the other first.'', p_invoice, _same_bill(p_invoice)), p_invoice);
  end if;
  update invoices set status = ''Ready to pay'' where id = p_invoice;');
-- A bill taken off hold is looked at again: its twin may have come in while it waited.
select pg_temp.swap('release_invoice_hold(text, text)', '  -- back through the match, exactly as when it was first entered', '  if _same_bill(i.id) is not null then
    update invoices set status = ''Possible duplicate'', note = format(''Possible duplicate of %s, entered while this was on hold.'', _same_bill(i.id)) where id = i.id;
    return a || jsonb_build_object(''status'', ''Possible duplicate'');
  end if;
  -- back through the match, exactly as when it was first entered');
-- Two presses at once: the second waits, and then sees what the first one did.
select pg_temp.swap('release_retainage(text, numeric, text)', 'held numeric := retainage_held(p_cc);', 'held numeric;');
select pg_temp.swap('release_retainage(text, numeric, text)', 'select * into c from construction_contracts where id = p_cc;
  if not found then raise exception ''No contract %'', p_cc; end if;', 'select * into c from construction_contracts where id = p_cc for update;
  if not found then raise exception ''No contract %'', p_cc; end if;
  held := retainage_held(p_cc);');
select pg_temp.swap('reissue_payment(text)', 'select * into p from payments where id = p_payment;', 'select * into p from payments where id = p_payment for update;');
select pg_temp.swap('reissue_payment(text)', 'order by run_date desc, id desc limit 1;', 'order by run_date desc, id desc limit 1 for update;');

-- Making a file is work of the office itself. Someone it was handed to for a while has to work there too.
select pg_temp.swap('_file_stop(text, text)', '  why := _numbers_stop();', '  if coalesce(person_rank(current_person_id(), p_dept), 0) = 0 and not chief_over(current_person_id(), p_dept) then
    return refuse(p_action, ''Files that hold full numbers are made in the office that pays from them. Being given an approval for a while doesn''''t reach them.''); end if;
  why := _numbers_stop();');

-- ------------------------------------------------------------------ a paycheck that went out in a bank file
-- Voiding it frees the pay for another run, so it asks first where the money is, as voiding a vendor's payment does. Without
-- that, a deposit that arrived and a printed check in its place would pay the person twice.
do $do$
declare def text := replace(pg_get_functiondef('void_paycheck(text, text)'::regprocedure), E'\r', ''); n int; i int; s text[];
begin
  s := array['p_reason text)', 'p_reason text, p_returned text default null)',
    '  update paychecks set status = ''Voided''', '  if c.method = ''direct_deposit'' and _in_bank_file(p_paycheck) is not null then
    if coalesce(p_returned, '''') not in (''Came back'', ''Never uploaded'') then
      return refuse(''payroll.check.void'', format(''%s is in bank file %s, so the person may already have the money. Say that the bank sent it back, or that the file was never uploaded.'', p_paycheck, _in_bank_file(p_paycheck)), p_paycheck) || ''{"ask": "returned"}'';
    end if;
    perform _money_returned(p_paycheck, p_returned);
    if _in_bank_file(p_paycheck) is not null then
      return refuse(''payroll.check.void'', format(''Noted. %s is also in bank file %s, made before that one. Say what happened to that file too.'', p_paycheck, _in_bank_file(p_paycheck)), p_paycheck) || ''{"ask": "returned"}'';
    end if;
  end if;
  update paychecks set status = ''Voided''',
    'voided: %s'', p_paycheck, trim(p_reason))', 'voided: %s'', p_paycheck, concat_ws(''; bank file: '', trim(p_reason), p_returned))'];
  for i in 1 .. cardinality(s) / 2 loop
    n := (length(def) - length(replace(def, s[2 * i - 1], ''))) / length(s[2 * i - 1]);
    if n <> 1 then raise exception '0613: void_paycheck changed (found % of "%")', n, left(s[2 * i - 1], 60); end if;
    def := replace(def, s[2 * i - 1], s[2 * i]);
  end loop;
  drop function void_paycheck(text, text);
  execute def;
end $do$;

select pg_temp.swap('payroll_person_app(uuid)', 'from deposit_elections where person = p_person order by effective desc limit 1;', 'from deposit_elections e where e.person = p_person and not _election_gone(e.person, e.last4, e.entered_at) order by e.effective desc, e.entered_at desc limit 1;');

select _hand_functions_to_app();
