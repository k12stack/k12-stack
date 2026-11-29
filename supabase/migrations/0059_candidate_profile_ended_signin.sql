-- Applied to the dev project on 2026-11-29 as migration 20261129012614_candidate_profile_ended_signin.

do $do$
declare src text;
begin
  select pg_get_functiondef('public.candidate_profile()'::regprocedure) into src;
  if src not like '%foreign_key_violation%' then
    src := replace(src, '    returning * into c;
  end if;', '    returning * into c;
  end if;
  exception when foreign_key_violation then
    -- the account behind this sign-in was deleted; the browser still holds its session
    return jsonb_build_object(''allowed'', false, ''reason'', ''This sign-in has ended. Sign out, then sign in again.'', ''signed_out'', true);
  end;
  begin');
    src := replace(src, E'declare c candidates;\nbegin\n', E'declare c candidates;\nbegin\n  begin\n');
    src := replace(src, E'  begin\n  return jsonb_build_object(''allowed'', true', E'  return jsonb_build_object(''allowed'', true');
    execute src;
  end if;
end $do$;
