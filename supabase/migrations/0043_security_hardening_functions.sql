-- Applied to the dev project on 2026-11-28 as migration 20261128215852_security_hardening_functions.

-- 1) Nobody without a session may call app functions, except the public bond dashboard and current_org (used by RLS)
do $$ declare f record; begin
  for f in select p.oid::regprocedure sig, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prokind = 'f'
             and p.proname not in ('public_bond_dashboard', 'current_org')
             and (has_function_privilege('anon', p.oid, 'execute')) loop
    execute format('revoke execute on function %s from public, anon', f.sig);
    if f.proname not like '\_%' then execute format('grant execute on function %s to authenticated', f.sig); end if;
  end loop;
end $$;

-- 2) Internal helpers are not part of the API: signed-in users can't call them directly
do $$ declare f record; begin
  for f in select p.oid::regprocedure sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prokind = 'f' and p.prosecdef
             and (p.proname ~ '^_(cy|it|net)_' or p.proname in ('_publish', 'write_audit', 'refuse', 'has_capability')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;

-- 3) Pin search_path on helpers that lacked it
do $$ declare f record; begin
  for f in select p.oid::regprocedure sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prokind = 'f'
             and p.proname in ('fy_of','_cell','_ok','_yes','role_rank','assignment_active','_net_code','_ups_proj','_hr_hash','_cy_ty_end','_cy_sy_start','_cy_add_bizdays','_cy_hours','money_text','retainage_limit','audit_no_change','invoice_digits','_hr_round_time','_hr_fy','geo_miles')
             and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%') loop
    execute format('alter function %s set search_path = public, pg_temp', f.sig);
  end loop;
end $$;

-- 4) Future functions get the same treatment when they are handed to the app role
create or replace function public._hand_functions_to_app() returns integer language plpgsql set search_path to 'public' as $function$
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
  -- New functions are executable by PUBLIC by default: close that, open the API to signed-in users, keep helpers private
  for f in select p.oid::regprocedure as sig, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prokind = 'f' and p.proname not in ('current_org', 'public_bond_dashboard')
              and has_function_privilege('anon', p.oid, 'execute') loop
    execute format('revoke execute on function %s from public, anon', f.sig);
    if f.proname like '\_%' then execute format('revoke execute on function %s from authenticated', f.sig);
    else execute format('grant execute on function %s to authenticated', f.sig); end if;
  end loop;
  return n;
end $function$;
