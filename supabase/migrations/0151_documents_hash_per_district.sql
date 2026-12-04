-- 0151 A filed document's hash is unique within a district, not across every district.
--
-- 0002 made documents.sha256 unique in the whole database, before there was more than one district (0011). Since
-- then two districts could not file the same file (a shared policy template, say): the second saw nothing behind
-- the wall, tried to insert, and failed on the other district's row. A sandbox or demo copy of a district that had
-- filed any document failed the same way, because the copy carries each document's hash with it.
-- "Paper is filed once" (CLAUDE.md, principle 4) is a rule inside a district; file_document already looks only
-- inside the caller's district, so nothing else changes.
drop index if exists documents_sha256_key;
create unique index if not exists documents_org_sha256_key on documents (org_id, sha256);

select _hand_functions_to_app();
