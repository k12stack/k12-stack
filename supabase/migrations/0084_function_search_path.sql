-- 0084: every function in public pins its search_path. Audit T-06, docs/audits/2026-11-schema-drift.md section 3.2,
-- plan step 2 (approved by the owner on 2026-11-29).
--
-- Production already has search_path = public, pg_temp on _er_add_business_days, _er_business_days_between and
-- _er_step_name (from a production-only migration); this brings the repo level with it. The same setting goes on the
-- functions from 0067-0082 that lacked it, so Supabase's security advisor (function_search_path_mutable) is clean when
-- they are applied. A function without a pinned search_path resolves names through whatever path the caller set.
-- None of these functions call extension functions, so public, pg_temp is enough.
do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig from pg_proc p
            where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
              and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%') loop
    execute format('alter function %s set search_path = public, pg_temp', f.sig);
  end loop;
end $$;

select _hand_functions_to_app();
