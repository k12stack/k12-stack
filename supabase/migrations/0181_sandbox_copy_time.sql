-- Opening a demo sandbox still failed after 0180, now with "canceling statement due to statement timeout".
-- Copying the demo district takes about 7 seconds on the hosted database (measured 2026-12-08: 20,543 rows across
-- every district table), and a signed-in call is cut off at 8. The copy grew past the limit as stacks were added.
-- The functions that copy a district get their own limit. PostgREST applies a function's statement_timeout to the
-- call (Supabase docs, "Timeouts: function level", read 2026-12-08). Nothing else is given more time.
-- Making the copy itself faster is in docs/backlog.md.
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosrc like '%_clone_org(%' and p.proname <> '_clone_org' loop
    execute format('alter function %s set statement_timeout = %L', f, '60s');
  end loop;
end $$;
notify pgrst, 'reload config';
