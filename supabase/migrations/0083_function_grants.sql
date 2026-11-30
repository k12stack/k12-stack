-- 0083: functions browsers must not call are closed to anon and authenticated.
-- Audit T-06, docs/audits/2026-11-schema-drift.md section 3.1. Plan approved by the owner on 2026-11-29 (section 5, step 1).
--
-- Why: Supabase grants EXECUTE on every new public function to anon, authenticated and service_role through default
-- privileges. Earlier migrations revoked from PUBLIC and anon, which leaves authenticated's own grant in place. Event
-- handlers, sweeps and authority calculators were therefore callable by any signed-in session, including an anonymous
-- demo visitor. sub_sweep_all was the worst case: it walks every district with open substitute jobs.
--
-- The rule, kept in one place (_internal_function) and applied by _hand_functions_to_app() after every migration:
--   internal = named in _internal_functions(), an event handler (name contains _on_), a sweep (name contains sweep),
--              a trigger function, or an underscore helper, unless a row-level policy, view, default or check
--              constraint uses it (those run with the caller's rights, so the caller needs EXECUTE).
-- Public portal functions (name starts with public_) stay open to anon: they are the no-sign-in API.
-- k12_app and service_role keep their own grants, so server code, cron and the event engine are unaffected.

-- Functions with API-style names that only the server calls. Add a name here when you add one like it.
create or replace function _internal_functions() returns text[]
language sql immutable set search_path = public, pg_temp as $$
  select array[
    -- authority calculators: the server checks authority with these; browsers call authorize() instead
    'approval_limit', 'board_threshold', 'chief_over', 'dept_for', 'person_rank', 'reports_to', 'setting_num',
    'requisition_checks', 'record_id', 'role_rank', 'assignment_active',
    -- run only from the event engine (it skips the approval path when called directly)
    'match_invoice',
    -- audit chain internals
    'audit_chain', 'audit_no_change', 'audit_row_hash', 'invoice_digits'
  ]::text[] $$;

create or replace function _internal_function(p_fn oid) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select p.proname = any (_internal_functions())
      or p.proname ~ '_on_' or p.proname ~ 'sweep'
      or p.prorettype = 'trigger'::regtype
      or (p.proname like '\_%' and not exists (
            select 1 from pg_depend d
             where d.refclassid = 'pg_proc'::regclass and d.refobjid = p.oid
               and d.classid in ('pg_policy'::regclass, 'pg_rewrite'::regclass, 'pg_attrdef'::regclass, 'pg_constraint'::regclass)))
    from pg_proc p where p.oid = p_fn $$;

create or replace function public._hand_functions_to_app() returns integer
language plpgsql set search_path to 'public' as $function$
declare f record; n int := 0;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
              and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                                    'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo',
                                    'register_renter', '_clone_org', 'reset_sandbox', 'my_organizations', '_enable_stacks') loop
    execute format('alter function %s owner to k12_app', f.sig);
    n := n + 1;
  end loop;
  -- New functions are executable by PUBLIC (plain Postgres) or anon and authenticated (Supabase defaults):
  -- close that, open the API to signed-in users, keep internal functions private
  for f in select p.oid::regprocedure as sig, p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prokind = 'f' and p.proname <> 'current_org' and p.proname not like 'public\_%'
              and has_function_privilege('anon', p.oid, 'execute') loop
    execute format('revoke execute on function %s from public, anon', f.sig);
    if not _internal_function(f.oid) and (select proname from pg_proc where oid = f.oid) not like '\_%' then
      execute format('grant execute on function %s to authenticated', f.sig);
    end if;
  end loop;
  -- Internal functions are closed whatever their history (0083)
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prokind = 'f' and _internal_function(p.oid)
              and (has_function_privilege('authenticated', p.oid, 'execute') or has_function_privilege('anon', p.oid, 'execute')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.sig);
  end loop;
  return n;
end $function$;

select _hand_functions_to_app();
revoke execute on function _internal_functions(), _internal_function(oid), _hand_functions_to_app() from public, anon, authenticated;
