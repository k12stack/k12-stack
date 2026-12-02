-- 0125 UX-07: a place for the district's own files, so a packing slip photographed on a phone is filed where it was
-- taken.
--
-- The documents service (0002: file_document, documents) already records each file once by its SHA-256 and links it
-- to the records it supports. What it lacked was somewhere for the bytes. This adds a private bucket,
-- district-documents, with one folder per district: staff of a district write into and read from that district's
-- folder only. document_upload_path(sha256, ext) names the place, so the browser never decides which district a file
-- goes to.
--
-- Receiving on a phone: photograph the packing slip, the browser hashes it, stores it, files it with a link to the
-- purchase order (file_document), then receives the order (receive_po). Nothing about receiving changes.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('district-documents', 'district-documents', false, 10485760,
  array['application/pdf', 'image/png', 'image/jpeg', 'image/heic', 'image/webp'])
on conflict (id) do nothing;

-- Dropped first, as in 0046: storage.objects survives a rebuild of the public schema.
drop policy if exists district_documents_insert on storage.objects;
drop policy if exists district_documents_read on storage.objects;
create policy district_documents_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'district-documents' and (storage.foldername(name))[1] = (select public.current_org())::text
              and (select public.current_level()) between 1 and 5);
create policy district_documents_read on storage.objects for select to authenticated
  using (bucket_id = 'district-documents' and (storage.foldername(name))[1] = (select public.current_org())::text
         and (select public.current_level()) between 1 and 5);

create or replace function document_upload_path(p_sha256 text, p_ext text default null)
returns text language sql stable security definer set search_path = public as $$
  select case when lower(p_sha256) ~ '^[0-9a-f]{64}$' and coalesce(current_level(), -1) between 1 and 5
              then current_org()::text || '/' || lower(p_sha256) || coalesce('.' || nullif(lower(regexp_replace(p_ext, '[^A-Za-z0-9]', '', 'g')), ''), '') end
$$;
grant execute on function document_upload_path(text, text) to authenticated;

select _hand_functions_to_app();
