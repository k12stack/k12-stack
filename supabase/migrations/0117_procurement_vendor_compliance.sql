-- 0117 BF-11: the vendor compliance file.
--
-- A vendor record had two yes-or-no flags, W-9 on file and conflict questionnaire on file, typed when the vendor
-- was added and never checked again. This gives each vendor a file of four items -- W-9, insurance certificate,
-- conflict of interest disclosure, certificate of interested parties -- each with a status, an expiry date and who
-- verified it, and shows what is missing wherever a person decides to buy from or pay the vendor.
--
-- What the law requires of which vendor has NOT been read for this migration: the source files for Local Gov't
-- Code ch. 176 (conflict disclosure), the certificate of interested parties (V-08 in the source pack) and the IRS
-- Form W-9 instructions are not in docs/knowledge-base/business-finance-sources/ (V-07, V-08, V-14). So:
--   * no item is required, and nothing is held, unless the district says so in its own settings;
--   * no deadline, threshold or form number is claimed as law: UNVERIFIED -- LEGAL REVIEW REQUIRED;
--   * every legal item says "Pause and confirm" where it is shown.
--
-- The tax id is never stored whole. The file keeps its last four digits, as 0093 does for bank accounts.
--
-- Retention: no series in Schedule GR was chosen for a vendor file in this migration, so the classification is
-- UNVERIFIED -- LEGAL REVIEW REQUIRED. Legal-hold guard on.

create table vendor_compliance (
  vendor             uuid not null references records(id),
  kind               text not null check (kind in ('w9', 'insurance', 'conflict_disclosure', 'interested_parties')),
  status             text not null default 'Missing' check (status in ('On file', 'Missing', 'Not required')),
  document           text,                          -- a document id from core documents, when one is attached
  expires            date,
  tax_id_last4       text check (tax_id_last4 is null or tax_id_last4 ~ '^[0-9]{4}$'),
  tax_classification text,
  note               text,
  recorded_by        uuid references people(id),
  recorded_at        timestamptz not null default now(),
  verified_by        uuid references people(id),
  verified_at        timestamptz
);
select _org_table('vendor_compliance');
select _legal_hold_guard_on('vendor_compliance');
alter table vendor_compliance add primary key (org_id, vendor, kind);
create policy vendor_compliance_staff on vendor_compliance for select to authenticated using ((select finance_staff()));
comment on column vendor_compliance.tax_id_last4 is 'The last four digits of the tax id only. The whole number is deliberately not stored anywhere in this system.';

-- The whole tax id cannot get in by the note either.
create or replace function _vendor_compliance_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if coalesce(new.note, '') ~ '\d{2}-?\d{7}|\d{3}-?\d{2}-?\d{4}' then
    raise exception 'That note looks like a whole tax id. The whole number is deliberately not stored anywhere in this system; keep the last four digits in their own field.'
      using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger vendor_compliance_guard before insert or update on vendor_compliance for each row execute function _vendor_compliance_guard();

insert into authority_rules (action, role_min, note, org_id)
select 'procurement.vendor.compliance', 'Specialist', 'Purchasing: record or verify a vendor''s paperwork', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'procurement.vendor.compliance');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options)
select o.id, x.k, x.v, x.b, 'Finance', x.l, x.d, x.t, 'cfo', x.opt
  from organizations o,
       (values ('vendor_compliance_required', '[]'::jsonb,
                'A district choice. Which documents the law requires from which vendors has not been verified (Local Gov''t Code ch. 176; the certificate of interested parties, V-08 in the source pack; IRS Form W-9 instructions): UNVERIFIED — LEGAL REVIEW REQUIRED.',
                'Vendor paperwork the district requires',
                'Items on this list show as a gap wherever someone decides to buy from or pay a vendor that does not have them on file and current. Items off the list are still shown, but not as gaps.',
                'list', '["w9", "insurance", "conflict_disclosure", "interested_parties"]'::jsonb),
               ('vendor_compliance_holds_payment', 'false'::jsonb,
                'A district choice. No law has been verified that requires holding a payment for missing vendor paperwork.',
                'Hold payments to vendors with a paperwork gap',
                'When on, a payment run that includes a vendor with a required item missing or expired is not released until it is fixed or the invoice is taken out of the run.',
                'boolean', null::jsonb)) x(k, v, b, l, d, t, opt)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- ---------------------------------------------------------------- one source: the file, and the profile's two flags follow it

-- The vendor profile's W-9 and questionnaire flags are read in other places (the Vendors screen, the IT stack's
-- purchase checks). They now follow the file, and the file follows them when an older function sets them.
create or replace function _vendor_profile_to_file() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if pg_trigger_depth() > 1 then return new; end if;
  -- A sandbox copy brings the file with it; copying the profile must not write it a second time.
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  insert into vendor_compliance (org_id, vendor, kind, status)
  select new.org_id, new.vendor, x.k, case when x.has then 'On file' else 'Missing' end
    from (values ('w9', new.w9_on_file), ('conflict_disclosure', new.ciq_on_file)) x(k, has)
  on conflict (org_id, vendor, kind) do update set status = excluded.status
   where vendor_compliance.status is distinct from excluded.status and vendor_compliance.status <> 'Not required';
  return new;
end $$;
create trigger vendor_profile_to_file after insert or update of w9_on_file, ciq_on_file on vendor_profiles
  for each row execute function _vendor_profile_to_file();

-- What is already on the profiles goes into the file once.
insert into vendor_compliance (org_id, vendor, kind, status)
select p.org_id, p.vendor, x.k, 'On file'
  from vendor_profiles p, lateral (values ('w9', p.w9_on_file), ('conflict_disclosure', p.ciq_on_file)) x(k, has)
 where x.has
on conflict do nothing;

-- ---------------------------------------------------------------- recording and verifying

create or replace function save_vendor_compliance(p_vendor_key text, p_kind text, p_status text, p_expires date,
  p_tax_id_last4 text, p_tax_classification text, p_note text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid; l4 text := nullif(regexp_replace(coalesce(p_tax_id_last4, ''), '\s', '', 'g'), '');
begin
  a := authorize('procurement.vendor.compliance', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s.', p_vendor_key)); end if;
  if p_kind is null or p_kind not in ('w9', 'insurance', 'conflict_disclosure', 'interested_parties') then
    return jsonb_build_object('allowed', false, 'reason', 'The file holds four items: w9, insurance, conflict_disclosure and interested_parties.');
  end if;
  if coalesce(p_status, '') not in ('On file', 'Missing', 'Not required') then
    return jsonb_build_object('allowed', false, 'reason', 'An item is On file, Missing or Not required.');
  end if;
  if l4 is not null and l4 !~ '^[0-9]{4}$' then
    return refuse('procurement.vendor.compliance',
      'Enter the last four digits of the tax id only. The whole number is deliberately not stored anywhere in this system.', p_vendor_key);
  end if;
  if coalesce(p_note, '') ~ '\d{2}-?\d{7}|\d{3}-?\d{2}-?\d{4}' then
    return refuse('procurement.vendor.compliance',
      'That note looks like a whole tax id. The whole number is deliberately not stored anywhere in this system.', p_vendor_key);
  end if;
  insert into vendor_compliance (vendor, kind, status, expires, tax_id_last4, tax_classification, note, recorded_by)
    values (v, p_kind, p_status, p_expires, case when p_kind = 'w9' then l4 end, case when p_kind = 'w9' then nullif(trim(p_tax_classification), '') end,
            nullif(trim(p_note), ''), current_person_id())
  on conflict (org_id, vendor, kind) do update set status = excluded.status, expires = excluded.expires,
    tax_id_last4 = coalesce(excluded.tax_id_last4, vendor_compliance.tax_id_last4),
    tax_classification = coalesce(excluded.tax_classification, vendor_compliance.tax_classification),
    note = excluded.note, recorded_by = excluded.recorded_by, recorded_at = now(), verified_by = null, verified_at = null;
  if p_kind in ('w9', 'conflict_disclosure') then
    insert into vendor_profiles (vendor) values (v) on conflict (vendor) do nothing;
    update vendor_profiles set w9_on_file = case when p_kind = 'w9' then p_status = 'On file' else w9_on_file end,
                               ciq_on_file = case when p_kind = 'conflict_disclosure' then p_status = 'On file' else ciq_on_file end
     where vendor = v;
  end if;
  perform write_audit('procurement.vendor.compliance', 'Allowed', format('%s %s: %s%s', p_vendor_key, p_kind, p_status,
                      coalesce(', expires ' || to_char(p_expires, 'YYYY-MM-DD'), '')));
  return a || jsonb_build_object('vendor', p_vendor_key, 'kind', p_kind, 'status', p_status);
end $$;

-- A second person confirms the document is what it says. Whoever recorded it cannot.
create or replace function verify_vendor_compliance(p_vendor_key text, p_kind text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c vendor_compliance;
begin
  select x.* into c from vendor_compliance x join records r on r.id = x.vendor where r.kind = 'vendor' and r.key = p_vendor_key and x.kind = p_kind;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s has no %s on record.', p_vendor_key, p_kind)); end if;
  a := authorize('procurement.vendor.compliance', dept_for('purchasing'), null, array_remove(array[c.recorded_by], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status <> 'On file' then return jsonb_build_object('allowed', false, 'reason', 'Only an item on file can be verified.'); end if;
  update vendor_compliance set verified_by = current_person_id(), verified_at = now() where org_id = c.org_id and vendor = c.vendor and kind = c.kind;
  perform write_audit('procurement.vendor.compliance', 'Allowed', format('%s %s verified', p_vendor_key, p_kind));
  return a || jsonb_build_object('vendor', p_vendor_key, 'kind', p_kind, 'verified', true);
end $$;

-- ---------------------------------------------------------------- what is missing

-- Every item that is not on file and current, with whether the district requires it. The basis says, for the
-- legal items, that the law behind them has not been checked.
create or replace function vendor_compliance_gaps(p_vendor uuid)
returns table (kind text, label text, required boolean, state text, sentence text, basis text)
language sql stable security definer set search_path = public as $$
  with req as (select coalesce(_setting('vendor_compliance_required'), '[]'::jsonb) as r),
       k(kind, label, basis, o) as (values
         ('w9', 'W-9', 'Pause and confirm: the IRS Form W-9 instructions have not been read (V-14).', 1),
         ('insurance', 'Insurance certificate', 'A district requirement, set in its own contracts and settings.', 2),
         ('conflict_disclosure', 'Conflict of interest disclosure', 'Pause and confirm: Local Gov''t Code ch. 176 has not been read (V-07).', 3),
         ('interested_parties', 'Certificate of interested parties', 'Pause and confirm: the law on certificates of interested parties has not been read (V-08).', 4))
  select k.kind, k.label, req.r ? k.kind,
         case when c.status is null or c.status = 'Missing' then 'missing' else 'expired' end,
         case when c.status is null or c.status = 'Missing' then format('%s not on file.', k.label)
              else format('%s expired %s.', k.label, to_char(c.expires, 'FMMonth FMDD, YYYY')) end,
         k.basis
    from k cross join req
    left join vendor_compliance c on c.vendor = p_vendor and c.kind = k.kind
   where finance_staff()
     and (c.status is null or c.status = 'Missing' or (c.status = 'On file' and c.expires is not null and c.expires < current_date))
   order by (req.r ? k.kind) desc, k.o
$$;

-- For the release decision: each vendor in a run with a required item missing or expired.
create or replace function payment_run_compliance(p_run text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('run', p_run,
           'holds', coalesce((_setting('vendor_compliance_holds_payment') #>> '{}')::boolean, false),
           'vendors', coalesce(jsonb_agg(jsonb_build_object('vendor', v.key, 'name', v.name, 'gaps', g.gaps) order by v.name), '[]'::jsonb))
    from (select distinct vendor from invoices where run = p_run) i
    join records v on v.id = i.vendor
    cross join lateral (select jsonb_agg(x.sentence order by x.kind) as gaps from vendor_compliance_gaps(i.vendor) x where x.required) g
   where g.gaps is not null and finance_staff()
$$;

-- ---------------------------------------------------------------- a gap holds a payment only if the district says so

do $$ declare d text; begin
  d := pg_get_functiondef('release_payment_run(text)'::regprocedure);
  if position('vendor_compliance_holds_payment' in d) = 0 then
    d := replace(d, $x$  if not (a ->> 'allowed')::boolean then return a; end if;
$x$, $x$  if not (a ->> 'allowed')::boolean then return a; end if;

  -- 0117: a district that holds payments for missing vendor paperwork.
  if coalesce((_setting('vendor_compliance_holds_payment') #>> '{}')::boolean, false) then
    declare held jsonb := payment_run_compliance(p_run) -> 'vendors';
    begin
      if jsonb_array_length(held) > 0 then
        return refuse('finance.payment.release', format('%s is held: the district holds payments to vendors with missing paperwork, and %s. Fix the paperwork or take the invoice out of the run.',
          p_run, (select string_agg(format('%s has %s', x ->> 'name', lower(array_to_string(array(select jsonb_array_elements_text(x -> 'gaps')), ' '))), '; ')
                    from jsonb_array_elements(held) x)), p_run);
      end if;
    end;
  end if;
$x$);
    if position('vendor_compliance_holds_payment' in d) = 0 then raise exception '0117 could not extend release_payment_run'; end if;
    execute d;
  end if;
end $$;

-- ---------------------------------------------------------------- bulk load

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''vendor_compliance''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'vendor_compliance' then
    perform _ok(save_vendor_compliance(_cell(r,'vendor'), _cell(r,'item'), coalesce(nullif(_cell(r,'status'), ''), 'On file'),
      nullif(_cell(r,'expires'), '')::date, _cell(r,'tax_id_last4'), _cell(r,'tax_classification'), _cell(r,'note')));
    return 'Recorded ' || _cell(r,'item') || ' for ' || _cell(r,'vendor');
  when 'account_codes' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('vendor_compliance', 'Vendor paperwork', 'One row per item in a vendor''s file: W-9, insurance certificate, conflict of interest disclosure, certificate of interested parties. Each loaded item is unverified until someone else in Purchasing verifies it. Never put a whole tax id in this file.', 'Purchasing (Specialist and above)', '[{"name": "vendor", "required": true, "type": "text", "help": "The vendor''s number.", "example": "V-COASTAL"}, {"name": "item", "required": true, "type": "text", "help": "w9, insurance, conflict_disclosure or interested_parties.", "example": "insurance"}, {"name": "status", "required": false, "type": "text", "help": "On file, Missing or Not required. Defaults to On file.", "example": "On file"}, {"name": "expires", "required": false, "type": "date", "help": "For an insurance certificate.", "example": "2027-06-30"}, {"name": "tax_id_last4", "required": false, "type": "text", "help": "For a W-9: the last four digits only.", "example": "4417"}, {"name": "tax_classification", "required": false, "type": "text", "help": "For a W-9.", "example": "Corporation"}, {"name": "note", "required": false, "type": "text", "help": "", "example": "General liability, $1M"}]'::jsonb, 8)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
