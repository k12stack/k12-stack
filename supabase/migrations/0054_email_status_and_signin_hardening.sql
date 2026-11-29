-- Applied to the dev project on 2026-11-29 as migration 20261129003705_email_status_and_signin_hardening.

create or replace function public.auth_user_for_email(p_email text) returns uuid
language sql stable security definer set search_path = public, auth as $$
  select id from auth.users where lower(email) = lower(trim(p_email)) and email_confirmed_at is not null limit 1
$$;
do $do$
declare src text;
begin
  select pg_get_functiondef('public.create_organization(text,text[],boolean)'::regprocedure) into src;
  if src not like '%app_metadata,provider%' then
    src := replace(src, 'if uid is null or coalesce((claims ->> ''is_anonymous'')::boolean, false) then',
      'if uid is null or coalesce((claims ->> ''is_anonymous'')::boolean, false) or coalesce(claims #>> ''{app_metadata,provider}'', '''') not in (''google'', ''azure'') then');
    execute src;
  end if;
  select pg_get_functiondef('public.request_reference(uuid)'::regprocedure) into src;
  if src not like '%email_status%' then
    src := replace(src, 'return jsonb_build_object(''allowed'', true, ''token'', r.token, ''email'', r.email);',
      'return jsonb_build_object(''allowed'', true, ''token'', r.token, ''email'', r.email) || coalesce((select jsonb_build_object(''email_status'', e.status, ''email_error'', e.error)
         from email_outbox e where e.application = r.application and e.kind = ''reference_request'' and e.to_email = lower(r.email) order by e.created_at desc limit 1), ''{}'');');
    execute src;
  end if;
  select pg_get_functiondef('public.log_communication(uuid,text,text,text,boolean)'::regprocedure) into src;
  if src not like '%email_status%' then
    src := replace(src, '  return jsonb_build_object(''allowed'', true);',
      '  return jsonb_build_object(''allowed'', true) || coalesce((select jsonb_build_object(''email_status'', e.status, ''email_error'', e.error)
         from email_outbox e where e.application = p_id and e.kind = ''candidate_update'' order by e.created_at desc limit 1), ''{}'');');
    execute src;
  end if;
  select pg_get_functiondef('public.submit_application(text,text,jsonb,uuid[],text,jsonb,jsonb)'::regprocedure) into src;
  src := replace(src, 'Sign in with Google to apply. Your profile', 'Sign in with Google or an emailed code to apply. Your profile');
  execute src;
end $do$;
