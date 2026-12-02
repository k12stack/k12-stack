-- 0126 UX-08: documents at the point of work.
--
-- A quote, an invoice image or a contract is attached where the decision is made (the requisition, the invoice, the
-- purchase order, the contract), through the documents service (0002, 0125). When the decision is made, each paper
-- behind it is sealed: its SHA-256 hash is recorded with who approved and when (principle 4, paper is filed once).
-- A file whose bytes no longer hash to the sealed value is reported as changed. And the papers are reachable from the
-- journal entry the decision led to.
--
--   approval_documents      one row per paper per approval: what was approved, the document, its hash, by whom, when
--   documents_for(kind, id) the papers for a record and the records around it (an invoice's order and requisition;
--                           an order's requisition and contract), each marked sealed or not
--   check_document(id, sha) compares a file's hash, taken again now, with the recorded one; a mismatch is written to
--                           the audit log as a changed file
--   documents_for_entry(e)  the papers behind a journal entry, through the record it posted from
--
-- Sealing runs in triggers on invoices and requisitions when an approval is recorded, so no approval function changes.

create table approval_documents (
  id          bigserial,
  record_kind text not null,
  record_id   text not null,
  step        text not null,
  document    uuid not null references documents(id),
  sha256      text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  approved_by uuid references people(id),
  approved_at timestamptz not null default now()
);
select _org_table('approval_documents');
select _legal_hold_guard_on('approval_documents');
alter table approval_documents add primary key (org_id, id);
create unique index approval_documents_once on approval_documents (org_id, record_kind, record_id, step, document);
create policy approval_documents_staff on approval_documents for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

-- The records a record's papers may hang on: itself, and for an invoice its order and requisition, for an order its
-- requisition and contract.
create or replace function _paper_trail(p_kind text, p_id text)
returns table (kind text, id text) language sql stable security definer set search_path = public as $$
  select p_kind, p_id
  union select 'purchase_order', i.po from invoices i where p_kind = 'invoice' and i.id = p_id and i.po is not null
  union select 'requisition', p.requisition from invoices i join purchase_orders p on p.id = i.po where p_kind = 'invoice' and i.id = p_id and p.requisition is not null
  union select 'requisition', p.requisition from purchase_orders p where p_kind = 'purchase_order' and p.id = p_id and p.requisition is not null
  union select 'contract', c.key from purchase_orders p join records c on c.id = p.contract where p_kind in ('purchase_order') and p.id = p_id
  union select 'contract', c.key from invoices i join purchase_orders p on p.id = i.po join records c on c.id = p.contract where p_kind = 'invoice' and i.id = p_id
$$;

create or replace function _seal_papers(p_kind text, p_id text, p_step text, p_by uuid)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into approval_documents (record_kind, record_id, step, document, sha256, approved_by)
  select distinct p_kind, p_id, p_step, d.id, d.sha256, p_by
    from documents d, _paper_trail(p_kind, p_id) t
   where d.links @> jsonb_build_array(jsonb_build_object('kind', t.kind, 'id', t.id))
  on conflict do nothing;
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function _seal_on_invoice_approval() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if new.approved_by is not null and old.approved_by is distinct from new.approved_by then
    perform _seal_papers('invoice', new.id, 'approved', new.approved_by);
  end if;
  if new.second_approved_by is not null and old.second_approved_by is distinct from new.second_approved_by then
    perform _seal_papers('invoice', new.id, 'second approval', new.second_approved_by);
  end if;
  return new;
end $$;
create trigger invoices_seal_papers after update of approved_by, second_approved_by on invoices
  for each row execute function _seal_on_invoice_approval();

create or replace function _seal_on_requisition_approval() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if new.approved_by is not null and old.approved_by is distinct from new.approved_by then
    perform _seal_papers('requisition', new.id, 'approved', new.approved_by);
  end if;
  return new;
end $$;
create trigger requisitions_seal_papers after update of approved_by on requisitions
  for each row execute function _seal_on_requisition_approval();

create or replace function documents_for(p_kind text, p_id text)
returns table (document uuid, title text, kind text, on_record text, sha256 text, storage_path text, filed_at timestamptz,
               sealed boolean, sealed_at timestamptz, sealed_by uuid, sealed_step text)
language sql stable security definer set search_path = public as $$
  select d.id, d.title, d.kind, t.kind || ' ' || t.id, d.sha256, d.storage_path, d.created_at,
         s.id is not null, s.approved_at, s.approved_by, s.step
    from _paper_trail(p_kind, p_id) t
    join documents d on d.links @> jsonb_build_array(jsonb_build_object('kind', t.kind, 'id', t.id))
    left join lateral (select * from approval_documents a where a.document = d.id order by a.approved_at limit 1) s on true
   where coalesce(current_level(), 0) between 1 and 5
   order by d.created_at
$$;
grant execute on function documents_for(text, text) to authenticated;

create or replace function documents_for_entry(p_entry text)
returns table (document uuid, title text, kind text, on_record text, sha256 text, storage_path text, filed_at timestamptz,
               sealed boolean, sealed_at timestamptz, sealed_by uuid, sealed_step text)
language sql stable security definer set search_path = public as $$
  select x.* from journal_entries e
   cross join lateral documents_for(
     case when exists (select 1 from invoices where id = e.source) then 'invoice'
          when exists (select 1 from purchase_orders where id = e.source) then 'purchase_order'
          else 'none' end, e.source) x
   where e.id = p_entry
$$;
grant execute on function documents_for_entry(text) to authenticated;

-- The file was fetched and hashed again by the browser. Same hash: unchanged. Different: changed, and the audit log
-- says so, because a sealed paper must not change after the decision it supported.
create or replace function check_document(p_document uuid, p_sha256 text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare d documents; sealed boolean;
begin
  if coalesce(current_level(), 0) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff can check district documents. Ask the business office.');
  end if;
  select * into d from documents where id = p_document;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such document. It may have been filed in another district.'); end if;
  sealed := exists (select 1 from approval_documents where document = d.id);
  if lower(p_sha256) = d.sha256 then
    return jsonb_build_object('allowed', true, 'same', true, 'sealed', sealed,
      'note', case when sealed then 'The file is exactly what was approved.' else 'The file is exactly what was filed.' end);
  end if;
  perform write_audit('core.document.changed', 'Denied', format('%s: filed as %s, now hashes to %s', d.title, d.sha256, lower(p_sha256)));
  return jsonb_build_object('allowed', true, 'same', false, 'sealed', sealed,
    'note', format('This file has changed since it was %s. The hash recorded then was %s. Treat the stored copy as unreliable and ask for the original.',
                   case when sealed then 'approved' else 'filed' end, left(d.sha256, 12)));
end $$;
grant execute on function check_document(uuid, text) to authenticated;

select _hand_functions_to_app();
