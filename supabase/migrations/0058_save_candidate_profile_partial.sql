-- Applied to the dev project on 2026-11-29 as migration 20261129011558_save_candidate_profile_partial.

create or replace function public.save_candidate_profile(p jsonb)
returns jsonb language plpgsql security definer set search_path to 'public' as $function$
declare has_creds boolean := jsonb_typeof(p->'credentials') = 'array';
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  perform candidate_profile();
  if coalesce(trim(p->>'full_name'), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter your full name.'); end if;
  if coalesce(trim(p->>'email'), '') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter a valid email address.'); end if;
  if coalesce(p->>'years_experience', '') !~ '^(\d{1,2})?$' then return jsonb_build_object('allowed', false, 'reason', 'Years of experience is a whole number.'); end if;
  -- only the fields sent are changed, so a short form (an application) never erases what the full profile holds
  update candidates set
    full_name = trim(p->>'full_name'),
    email = lower(trim(p->>'email')),
    phone = case when p ? 'phone' then nullif(trim(p->>'phone'), '') else phone end,
    city = case when p ? 'city' then nullif(trim(p->>'city'), '') else city end,
    state = case when p ? 'state' then nullif(upper(trim(p->>'state')), '') else state end,
    zip = case when p ? 'zip' then nullif(trim(p->>'zip'), '') else zip end,
    headline = case when p ? 'headline' then nullif(trim(p->>'headline'), '') else headline end,
    summary = case when p ? 'summary' then nullif(trim(p->>'summary'), '') else summary end,
    years_experience = case when p ? 'years_experience' then nullif(p->>'years_experience', '')::int else years_experience end,
    certifications = case
      when has_creds then nullif((select string_agg(trim(x->>'name') || coalesce(' (' || nullif(trim(x->>'kind'), '') || ')', ''), '; ' order by o)
                                  from jsonb_array_elements(p->'credentials') with ordinality t(x, o) where coalesce(trim(x->>'name'), '') <> ''), '')
      when p ? 'certifications' then nullif(trim(p->>'certifications'), '')
      else certifications end,
    credentials = case when has_creds
      then (select coalesce(jsonb_agg(x order by o), '[]') from jsonb_array_elements(p->'credentials') with ordinality t(x, o) where coalesce(trim(x->>'name'), '') <> '')
      else credentials end,
    education = case when jsonb_typeof(p->'education') = 'array' then p->'education' else education end,
    experience = case when jsonb_typeof(p->'experience') = 'array' then p->'experience' else experience end,
    refs = case when jsonb_typeof(p->'refs') = 'array' then p->'refs' else refs end,
    preferences = case when jsonb_typeof(p->'preferences') = 'object' then coalesce(preferences, '{}') || (p->'preferences') else preferences end,
    work_authorized = coalesce((p->>'work_authorized')::boolean, work_authorized),
    updated_at = now()
  where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $function$;
