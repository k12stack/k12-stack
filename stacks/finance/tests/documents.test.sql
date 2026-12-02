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
select t_ok((select count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname like 'district_documents_%') = 2,
  'Staff write into and read from their own district''s folder only');

-- ===== Receiving with a packing slip =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(file_document('Packing slip, PO-1', 'packing_slip', :'H1', document_upload_path(:'H1', 'jpg'), '[{"kind":"purchase_order","id":"PO-1"}]'::jsonb)),
  'A packing slip is filed with the order it came with');
select t_ok(exists (select 1 from documents where sha256 = :'H1' and links @> '[{"kind":"purchase_order","id":"PO-1"}]'), 'and is linked to it');
reset role;
