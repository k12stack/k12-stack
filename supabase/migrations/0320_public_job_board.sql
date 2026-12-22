-- 0320: the public job board opens for visitors again, and a sample posting never collects a real person's details.
--
-- What broke. The job board has to look across districts, so seven functions are owned by postgres instead of k12_app
-- (approved by the owner, Nov 2026; docs/organizations.md, "The reviewed cross-district functions"). 0047 told
-- _hand_functions_to_app() to leave them alone. 0083 rewrote that function without them, so it handed all seven to
-- k12_app, behind the organization wall. A visitor belongs to no organization, so _hire_orgs found no district:
-- the board listed no jobs, and applying answered "No such district."
--
-- _hire_orgs is also how the district portals, the Board page, the finance page and the signature check find a district
-- from its web address, so they open again with it. Each switches into that one district and reads behind its wall.

-- ------------------------------------------------------------------ 1. The hand-over function knows the seven again
-- Same as 0083 except for the list. Named one by one, never "public_%": a new public_ function stays behind the wall
-- unless the owner adds it to docs/organizations.md and core/tests/orgs.test.sql.
create or replace function public._hand_functions_to_app() returns integer
language plpgsql set search_path to 'public' as $function$
declare f record; n int := 0;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
              and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                                    'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo',
                                    'register_renter', '_clone_org', 'reset_sandbox', 'my_organizations', '_enable_stacks',
                                    -- the public job board
                                    '_hire_orgs', 'public_jobs', 'public_job', 'public_districts', 'my_applications',
                                    'public_reference_form', 'public_submit_reference') loop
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

alter function _hire_orgs(text) owner to postgres;
alter function public_jobs(text, text, text, text, text, int, int) owner to postgres;
alter function public_job(text, text) owner to postgres;
alter function public_districts() owner to postgres;
alter function my_applications() owner to postgres;
alter function public_reference_form(uuid) owner to postgres;
alter function public_submit_reference(uuid, jsonb, boolean) owner to postgres;
-- k12_app no longer owns them, and its own functions (applying, the portals, the Board page) call them
grant execute on function _hire_orgs(text), public_jobs(text, text, text, text, text, int, int), public_job(text, text), public_districts(),
  my_applications(), public_reference_form(uuid), public_submit_reference(uuid, jsonb, boolean) to k12_app, service_role;

-- ------------------------------------------------------------------ 2. A sample posting takes a made-up application
-- The demo's postings show how a listing and an application work. The job isn't real, so nobody should type their name,
-- phone, references or misconduct answers into it. In a demo sandbox the server fills in the whole application with a
-- made-up person, whatever the browser sends, and nothing is kept on a candidate profile.
create or replace function _hire_sample_application(j job_postings, p_name text default null, p_refs int default 3) returns jsonb
language sql stable set search_path = public, pg_temp as $$
  with who as (select coalesce(p_name, 'Sam Sample (synthetic)') as name)
  select jsonb_build_object(
    'profile', jsonb_build_object('full_name', who.name, 'email', 'sam.sample@example.com', 'phone', '(555) 010-0100',
      'city', 'Cedar Springs', 'state', 'TX', 'zip', '77000', 'headline', 'Made-up applicant for the demo', 'years_experience', 0,
      'certifications', coalesce(j.certification, 'None listed'), 'work_authorized', true,
      'education', jsonb_build_array(jsonb_build_object('school', 'Sample State University', 'degree', 'B.S.', 'field', 'Education', 'year', '2022')),
      'experience', jsonb_build_array(jsonb_build_object('employer', 'Sample ISD', 'title', 'Volunteer', 'from', '2026-01', 'to', '',
        'duties', 'Helped staff at a made-up district', 'reason_left', ''))),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('kind', k, 'name', 'Sample ' || lower(k) || '.pdf', 'path', 'demo/sample.pdf')), '[]')
                from unnest(j.attachments) k),
    'letter', 'This is a sample letter from a made-up applicant.',
    'answers', (select coalesce(jsonb_object_agg(q->>'id', coalesce(
                    (select opt from jsonb_array_elements_text(case when jsonb_typeof(q->'options') = 'array' then q->'options' else '[]' end) opt
                      where opt is distinct from q->>'knockout' limit 1), 'A sample answer.')), '{}')
                  from jsonb_array_elements(j.questions) q),
    'refs', (select jsonb_agg(jsonb_build_object('name', 'Sample Reference ' || n || ' (synthetic)', 'title', case when n = 1 then 'Principal' else 'Teacher' end,
               'organization', 'Sample ISD', 'relationship', case when n = 1 then 'Supervisor' else 'Colleague' end,
               'email', 'reference' || n || '@example.com', 'supervisor', n = 1)) from generate_series(1, greatest(p_refs, 1)) n),
    'affidavit', jsonb_build_object('signed_name', who.name,
      'answers', jsonb_build_object('q1', true, 'q2', true, 'q3', false, 'q4', false, 'q5', false, 'q6', false, 'q7', false, 'q8', false)))
  from who
$$;

do $$
declare def text; was text;
begin
  def := pg_get_functiondef('careers_job(text, text)'::regprocedure);
  -- the shared demo district itself takes no applications: a visitor's go to their own private copy of it
  was := def; def := replace(def, 'and (o.kind = ''sandbox'' or not anon),', 'and (o.kind = ''sandbox'' or (o.kind = ''district'' and not anon)),');
  if def = was then raise exception 'careers_job: can_apply patch did not apply'; end if;
  was := def; def := replace(def, '''sandbox'', o.kind = ''sandbox'', ''needs_sandbox''',
    '''sample_application'', case when o.kind = ''sandbox'' then _hire_sample_application(j, case when j.visibility = ''Internal'' and employee
      then (select full_name from people where id = me_person) end,
      coalesce((select (value #>> ''{}'')::int from settings where key = ''hr_min_references''), 3)) end,
    ''sandbox'', o.kind = ''sandbox'', ''needs_sandbox''');
  if def = was then raise exception 'careers_job: sample patch did not apply'; end if;
  execute def;

  def := pg_get_functiondef('submit_application(text, text, jsonb, uuid[], text, jsonb, jsonb)'::regprocedure);
  -- Without this, a person signed in with a real account could file into the shared demo district, which is copied to every visitor.
  was := def; def := replace(def, '  anon := _hire_anon();',
    '  if o.kind = ''demo'' then return jsonb_build_object(''allowed'', false, ''reason'', ''This is a sample posting, not a real job. It takes only the made-up application in the demo.''); end if;
  anon := _hire_anon();');
  if def = was then raise exception 'submit_application: demo patch did not apply'; end if;
  was := def; def := replace(def, 'any_yes boolean := false; i int; due date;', 'any_yes boolean := false; i int; due date; sample jsonb;');
  if def = was then raise exception 'submit_application: declare patch did not apply'; end if;
  was := def; def := replace(def, '  select * into c from candidates where auth_user_id = auth.uid();',
    '  if o.kind = ''sandbox'' then
    -- a sample posting: a made-up person applies, and whatever the browser sent is left out (0320)
    sample := _hire_sample_application(j, case when employee then (select full_name from people where id = me_person) end,
      coalesce((select (value #>> ''{}'')::int from settings where key = ''hr_min_references''), 3));
    c := jsonb_populate_record(null::candidates, sample->''profile'');
    c.auth_user_id := auth.uid();
    ans := sample->''answers''; refs := sample->''refs''; aff := sample->''affidavit''; p_letter := sample->>''letter'';
  else
    select * into c from candidates where auth_user_id = auth.uid();
  end if;');
  if def = was then raise exception 'submit_application: profile patch did not apply'; end if;
  was := def; def := replace(def, 'and f.id = any(coalesce(p_files, ''{}''));', 'and f.id = any(coalesce(p_files, ''{}''));
  if sample is not null then files := sample->''files''; end if;');
  if def = was then raise exception 'submit_application: files patch did not apply'; end if;
  was := def; def := replace(def, 'update candidates set refs = refs_in, updated_at = now() where auth_user_id = auth.uid();',
    'if sample is null then update candidates set refs = refs_in, updated_at = now() where auth_user_id = auth.uid(); end if;');
  if def = was then raise exception 'submit_application: references patch did not apply'; end if;
  execute def;
end $$;

select _hand_functions_to_app();
revoke execute on function _hand_functions_to_app() from public, anon, authenticated;
grant execute on function _hire_sample_application(job_postings, text, int) to k12_app, service_role;
