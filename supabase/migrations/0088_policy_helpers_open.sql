-- 0088: a helper that a row-level policy calls must be executable by signed-in users.
-- Found while rehearsing the production catch-up (audit T-07, 2026-11-30).
--
-- 0074 grants _legal_overseer(uuid) to authenticated because the legal_review_items read policy calls it. But 0074 ran
-- before 0083, and the older _hand_functions_to_app() it ends with took authenticated off every underscore function.
-- Built in order under Supabase's default privileges, any signed-in read of legal_review_items failed with
-- "permission denied for function _legal_overseer". 0083 keeps policy helpers open but never gives a lost grant back.
-- This restores the grant for every helper a policy depends on. It changes nothing where the grant is already there.
do $$ declare f record; begin
  for f in select distinct p.oid::regprocedure as sig from pg_proc p
             join pg_depend d on d.refclassid = 'pg_proc'::regclass and d.refobjid = p.oid and d.classid = 'pg_policy'::regclass
            where p.pronamespace = 'public'::regnamespace and not has_function_privilege('authenticated', p.oid, 'execute') loop
    execute format('grant execute on function %s to authenticated', f.sig);
  end loop;
end $$;
select _hand_functions_to_app();
