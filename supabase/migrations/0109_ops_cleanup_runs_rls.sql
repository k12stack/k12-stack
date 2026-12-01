-- Row-level security on ops.cleanup_runs (work order 2026-12-01, task 11; Supabase security advisor, critical).
--
-- The weekly demo cleanup (0045) logs each run here. The ops schema is already closed to anon and authenticated, so
-- no browser could reach the table, but it was the one table in the project without row-level security, and a later
-- grant could have exposed it. No policy is added: only ops.purge_demo(), running as the table's owner from cron,
-- writes it, and the owner is not subject to row-level security. Nobody reads it from the app.
alter table ops.cleanup_runs enable row level security;
revoke all on ops.cleanup_runs from public, anon, authenticated;

select _hand_functions_to_app();
