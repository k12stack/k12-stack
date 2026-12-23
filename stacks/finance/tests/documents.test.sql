-- UX-07 and UX-08: the district's own files (0125, 0126).
-- Run: core/tests/run.sh stacks/finance/tests/documents.test.sql
--
-- Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk.
\set TOM '00000000-0000-0000-0000-000000000011'
\set ANA '00000000-0000-0000-0000-000000000012'
\set H1  '3f1c0c5e8f6a4b2d9e7a1c3b5d7f9e0a2c4e6a8b0d2f4a6c8e0b2d4f6a8c0e2a'
set role authenticated;

-- ===== Where a file goes =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(document_upload_path(:'H1', 'JPG') = current_org()::text || '/' || :'H1' || '.jpg', 'A file goes in the district''s own folder, named by its hash');
select t_ok(document_upload_path('not-a-hash', 'jpg') is null, 'Something that is not a SHA-256 hash gets no place');
select t_ok(document_upload_path(:'H1', 'j/../pg') = current_org()::text || '/' || :'H1' || '.jpg', 'and an extension cannot climb out of the folder');
reset role;
select t_ok(exists (select 1 from storage.buckets where id = 'district-documents' and not public), 'The bucket is private');
select t_ok((select array_agg(policyname::text order by policyname::text) from pg_policies where schemaname = 'storage' and tablename = 'objects'
              and policyname like 'district_documents_%') = array['district_documents_insert', 'district_documents_read', 'district_documents_trustee_read'],
  'Staff write into and read from their own district''s folder only, and a trustee has one way in');
select t_ok((select qual ~ 'trustee_file_access' and cmd = 'SELECT' from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'district_documents_trustee_read'),
  'which is to read, and only a paper the server says is in a packet of theirs (0362)');

-- ===== Receiving with a packing slip =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(file_document('Packing slip, PO-1', 'packing_slip', :'H1', document_upload_path(:'H1', 'jpg'), '[{"kind":"purchase_order","id":"PO-1"}]'::jsonb)),
  'A packing slip is filed with the order it came with');
select t_ok(exists (select 1 from documents where sha256 = :'H1' and links @> '[{"kind":"purchase_order","id":"PO-1"}]'), 'and is linked to it');
reset role;

-- ===== UX-08: papers where the decision is made, sealed when it is made =====
\set TESS '00000000-0000-0000-0000-000000000013'
\set H2  '9b2e4d6f8a0c1e3a5b7d9f1a3c5e7a9b1d3f5a7c9e1b3d5f7a9c1e3a5b7d9f1a'
\set H3  '0000000000000000000000000000000000000000000000000000000000000000'
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'DOC-1', current_date - 2, 480, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as inv \gset
select file_document('Invoice DOC-1 as received', 'invoice_image', :'H2', document_upload_path(:'H2', 'pdf'), jsonb_build_array(jsonb_build_object('kind', 'invoice', 'id', :'inv'))) ->> 'id' as doc \gset
select t_ok(exists (select 1 from documents_for('invoice', :'inv') where document = :'doc'::uuid and not sealed), 'The invoice image is attached where the invoice is decided, not yet sealed');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(approve_invoice(:'inv')), 'The invoice is approved');
select t_ok((select sealed and sha256 = :'H2' and sealed_by = :'TESS'::uuid from documents_for('invoice', :'inv') where document = :'doc'::uuid),
  'Approving it seals the paper: its hash is recorded with who approved');
select t_ok((select count(*) from approval_documents where record_id = :'inv' and sha256 = :'H2') = 1, 'once');
select t_ok((check_document(:'doc'::uuid, :'H2')) ->> 'same' = 'true', 'The same file checks out');
select t_ok((check_document(:'doc'::uuid, :'H3')) ->> 'same' = 'false' and (check_document(:'doc'::uuid, :'H3')) ->> 'note' like 'This file has changed since it was approved%',
  'A file that no longer hashes to the sealed value is reported as changed');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'core.document.changed'), 'and the change is in the audit log');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select id as je from journal_entries where source = :'inv' order by id limit 1 \gset
select t_ok(exists (select 1 from documents_for_entry(:'je') where document = :'doc'::uuid), 'The paper is reachable from the journal entry the approval posted');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000099', false);
select t_ok(not exists (select 1 from documents_for('invoice', :'inv')), 'Someone who is not district staff sees no papers');
reset role;
