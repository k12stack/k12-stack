-- 0205 Fix to 0204, found when the signatures function first ran on the dev project (2026-12-10): the sealing queue
-- (signature_seal_queue, run by the signatures function as the service role, across every district) reads
-- sig_envelopes, and Supabase does not grant the service role new tables by default ("permission denied for table
-- sig_envelopes"). The service role bypasses row-level security; this grants it reading that one table, as 0053 does
-- for email_outbox. Nothing else changes: every other sealing step is a server function that checks its district.
grant select on sig_envelopes to service_role;
