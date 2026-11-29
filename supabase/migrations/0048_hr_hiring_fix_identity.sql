-- Applied to the dev project on 2026-11-28 as migration 20261128231054_hr_hiring_fix_identity.

-- Read the caller from the signed token, not auth.users (k12_app has no access to the auth schema's tables).
create or replace function _hire_anon() returns boolean language sql stable set search_path = public, pg_temp as $$
  select coalesce((auth.jwt() ->> 'is_anonymous')::boolean, auth.uid() is null)
$$;
-- These run with the caller's rights, so the public board (owned by postgres) sees every district's brand and campus
alter function _hire_card(job_postings, text, text, text) security invoker;

create or replace function candidate_profile() returns jsonb
language plpgsql security definer set search_path = public as $$
declare c candidates;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  select * into c from candidates where auth_user_id = auth.uid();
  if not found then
    insert into candidates (auth_user_id, email, full_name)
    values (auth.uid(), nullif(auth.jwt() ->> 'email', ''), coalesce(auth.jwt() -> 'user_metadata' ->> 'full_name', auth.jwt() -> 'user_metadata' ->> 'name'))
    returning * into c;
  end if;
  return jsonb_build_object('allowed', true, 'profile', to_jsonb(c) - 'auth_user_id', 'anonymous', _hire_anon(),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'name', f.file_name, 'size', f.size_bytes, 'path', f.storage_path, 'uploaded', f.uploaded_at) order by f.uploaded_at desc), '[]')
              from candidate_files f where f.auth_user_id = auth.uid()));
end $$;

create or replace function careers_job(p_district text, p_job_no text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; j job_postings; base jsonb; me_person uuid; employee boolean := false; applied jsonb; anon boolean := _hire_anon();
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  base := public_job(p_district, p_job_no);
  perform set_config('k12.org', o.id::text, true);
  select * into j from job_postings where job_no = upper(p_job_no);
  if j.id is null then return jsonb_build_object('found', false); end if;
  me_person := current_person_id();
  employee := me_person is not null and exists (select 1 from hr_employees e where e.person = me_person and e.status <> 'Terminated');
  if not coalesce((base->>'found')::boolean, false) then
    -- an internal-only job is shown only to the district's own employees
    if j.visibility <> 'Internal' or not employee then return jsonb_build_object('found', false); end if;
    base := _hire_card(j, o.slug, o.name, o.kind) || jsonb_build_object('found', true, 'open', _hire_live(j), 'status', j.status, 'summary', j.summary,
      'duties', j.duties, 'qualifications', j.qualifications, 'attachments', to_jsonb(j.attachments), 'questions', j.questions, 'internal_only', true);
  end if;
  select jsonb_build_object('id', a.id, 'app_no', a.app_no, 'status', _hire_candidate_status(a.status), 'submitted_at', a.submitted_at) into applied
    from applications a where a.posting = j.id and a.candidate = auth.uid() and auth.uid() is not null;
  return base || jsonb_build_object('signed_in', auth.uid() is not null, 'anonymous', anon, 'employee', employee,
    'sandbox', o.kind = 'sandbox', 'needs_sandbox', o.kind = 'demo',
    'can_apply', _hire_live(j) and applied is null and (j.visibility <> 'Internal' or employee) and auth.uid() is not null
                 and (o.kind = 'sandbox' or not anon),
    'applied', applied, 'min_references', coalesce((select (value #>> '{}')::int from settings where key = 'hr_min_references'), 3));
end $$;

-- submit_application: same rules; identity from the token, and the references are kept on the profile for next time
do $$
declare def text;
begin
  def := pg_get_functiondef('submit_application(text, text, jsonb, uuid[], text, jsonb, jsonb)'::regprocedure);
  def := replace(def, 'anon := coalesce((select is_anonymous from auth.users where id = auth.uid()), true);', 'anon := _hire_anon();');
  def := replace(def, 'update candidates set refs = refs where auth_user_id = auth.uid() and jsonb_array_length(candidates.refs) = 0;',
                      'update candidates set refs = refs_in, updated_at = now() where auth_user_id = auth.uid();');
  def := replace(def, 'refs jsonb := coalesce(p_refs, ''[]'');', 'refs jsonb := coalesce(p_refs, ''[]''); refs_in jsonb := coalesce(p_refs, ''[]'');');
  if position('_hire_anon()' in def) = 0 or position('refs_in' in def) = 0 then raise exception 'submit_application patch did not apply'; end if;
  execute def;
end $$;
select _hand_functions_to_app();
grant execute on all functions in schema public to k12_app, service_role;
