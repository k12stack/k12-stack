-- A demo sandbox could not be thrown away once it held a public information request.
--
-- The history of a request only grows (0174): its guard refused every edit and every delete. That is right inside a
-- district. But a sandbox is deleted whole, when a visitor presses "Start over" (reset_sandbox) and when its seven
-- days are up (ops.purge_demo), and the guard refused that too. "Start over" failed, and the weekly cleanup skipped every
-- such sandbox, from the day the Public Information demo data was loaded.
--
-- The guard now does what the legal hold guard does (0070): when the organization itself is already gone, the rows
-- go with it; organizations has its own guard, and only a sandbox can be deleted. Inside an organization that still
-- exists nothing changes: no entry is edited, none is removed.
--
-- Starting over also deletes a whole district's rows in one call, so it gets its own time limit, as opening a
-- sandbox did in 0181.
--
-- core/tests/sandbox_full_demo.test.sql now starts over and purges on the fully seeded demo district.

create or replace function _pir_history_only_grows() returns trigger language plpgsql set search_path = public as $$
begin
  -- When a whole organization is deleted the parent row is already gone; organizations has its own guard.
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'The history of a request is never edited or removed.' using errcode = 'check_violation';
end $$;

alter function reset_sandbox() set statement_timeout = '60s';
notify pgrst, 'reload config';
select _hand_functions_to_app();
